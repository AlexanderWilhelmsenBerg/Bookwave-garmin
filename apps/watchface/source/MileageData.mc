using Toybox.Activity;
using Toybox.Complications;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.UserProfile;
using Toybox.Weather;

module MileageData {
    const WEEKDAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    const MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
    const MONTH_START = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    const MAX_FEED_AGE_MS = 1800000l;
    const MAX_WEATHER_AGE_SECONDS = 7200;

    function leap(year) {
        return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
    }

    function isoWeek(year, month, day, sundayBasedDay) {
        var ordinal = MONTH_START[month - 1] + day + ((month > 2 && leap(year)) ? 1 : 0);
        var mondayBasedDay = (sundayBasedDay + 5) % 7 + 1;
        var thursday = ordinal + 4 - mondayBasedDay;
        var daysThisYear = leap(year) ? 366 : 365;
        if (thursday > daysThisYear) {
            return 1;
        }
        if (thursday < 1) {
            thursday += leap(year - 1) ? 366 : 365;
        }
        return (thursday - 1) / 7 + 1;
    }

    function dateLabel(date) {
        return WEEKDAYS[date.day_of_week - 1] + " " + date.day.toString() + " " + MONTHS[date.month - 1]
            + "  |  W" + isoWeek(date.year, date.month, date.day, date.day_of_week).format("%02d");
    }

    function sample(type) {
        try {
            var result = Complications.getComplication(new Complications.Id(type));
            return result == null ? null : result.value;
        } catch (unavailable) {
            return null;
        }
    }

    function progress(position, duration) {
        if (position == null || duration == null || position < 0 || duration <= 0 || position > duration) {
            return null;
        }
        return Math.round(100.0f * position.toFloat() / duration.toFloat()).toNumber();
    }

    // Only decimal fields are converted. A partial parse such as "10ms" is invalid.
    function decimal(value) {
        if (value.length() == 0 || value.length() > 16) {
            return null;
        }
        for (var i = 0; i < value.length(); i++) {
            if ("0123456789".find(value.substring(i, i + 1)) == null) {
                return null;
            }
        }
        return value.toLong();
    }

    function fieldsOf(value) {
        var fields = [];
        var start = 0;
        for (var i = 0; i < value.length(); i++) {
            if (value.substring(i, i + 1).equals("|")) {
                fields.add(start == i ? "" : value.substring(start, i));
                start = i + 1;
            }
        }
        fields.add(start == value.length() ? "" : value.substring(start, value.length()));
        return fields;
    }

    // Metadata stays in the protected publisher. The face only keeps numeric display fields.
    function playback(value, nowMs) {
        if (!(value instanceof Lang.String) || value.length() > 800) {
            return null;
        }
        var fields = fieldsOf(value);
        var version = fields[0];
        if ((!version.equals("1") || fields.size() != 10) && (!version.equals("2") || fields.size() != 12)) {
            return null;
        }
        var source = fields[1];
        if (!source.equals("PHONE") && !source.equals("GARMIN")) {
            return null;
        }
        if (!fields[7].equals("authorized")) {
            return null;
        }
        var state = fields[4];
        if (!state.equals("playing") && !state.equals("paused") && !state.equals("unknown")) {
            return null;
        }
        var observed = decimal(fields[2]);
        if (observed == null || observed > nowMs || nowMs - observed > MAX_FEED_AGE_MS) {
            return null;
        }
        var event = decimal(fields[3]);
        if (event != null && event > nowMs) {
            return null;
        }
        var book = progress(decimal(fields[5]), decimal(fields[6]));
        var chapter = version.equals("2") ? progress(decimal(fields[10]), decimal(fields[11])) : null;
        if (book == null && chapter == null) {
            return null;
        }
        return {:book => book, :chapter => chapter, :source => source, :state => state,
            :observed => observed, :event => event};
    }

    function selectPlayback(phone, watch) {
        if (phone == null || watch == null) {
            return phone == null ? watch : phone;
        }
        // Two real event times can be compared. Receipt time never breaks a source conflict.
        if (phone[:event] != null && watch[:event] != null && phone[:event] != watch[:event]) {
            return phone[:event] > watch[:event] ? phone : watch;
        }
        if (phone[:state].equals("playing") != watch[:state].equals("playing")) {
            return phone[:state].equals("playing") ? phone : watch;
        }
        if (watch[:state].equals("unknown") != phone[:state].equals("unknown")) {
            return phone[:state].equals("unknown") ? watch : phone;
        }
        return null;
    }

    function yrWeather(value, nowSeconds) {
        if (!(value instanceof Lang.String) || value.length() > 165) {
            return null;
        }
        var fields = fieldsOf(value);
        if (fields.size() != 4 || !fields[0].equals("YR1")) {
            return null;
        }
        var asOf = decimal(fields[1]);
        if (asOf == null || asOf > nowSeconds || nowSeconds - asOf > MAX_WEATHER_AGE_SECONDS) {
            return null;
        }
        var temperature = fields[2];
        var negative = temperature.length() > 0 && temperature.substring(0, 1).equals("-");
        var digits = negative ? temperature.substring(1, temperature.length()) : temperature;
        var magnitude = decimal(digits);
        if (magnitude == null || magnitude > 80) {
            return null;
        }
        return weatherLabel(fields[3], temperature, "Yr");
    }

    function weatherLabel(place, temperature, source) {
        if (place != null && place.length() > 18) {
            place = place.substring(0, 17) + "…";
        }
        var prefix = place == null || place.length() == 0 ? "" : place + " · ";
        return prefix + temperature + "°C · " + source;
    }

    function garminWeather(nowSeconds) {
        var conditions = Weather.getCurrentConditions();
        if (conditions == null || conditions.temperature == null || conditions.observationTime == null) {
            return "WEATHER —";
        }
        var age = nowSeconds - conditions.observationTime.value();
        if (age < 0 || age > MAX_WEATHER_AGE_SECONDS) {
            return "WEATHER —";
        }
        return weatherLabel(conditions.observationLocationName, conditions.temperature.toString(), "Garmin");
    }

    function runningTotals(date) {
        var metersMonth = 0.0f;
        var metersYear = 0.0f;
        var coversMonth = false;
        var coversYear = false;
        var history = UserProfile.getUserActivityHistory();
        if (history == null) {
            return ["—", "—"];
        }
        var entry = history.next();
        while (entry != null) {
            if (entry.startTime != null) {
                var start = Gregorian.info(entry.startTime, Time.FORMAT_SHORT);
                coversYear = coversYear || start.year < date.year;
                coversMonth = coversMonth || start.year < date.year
                    || (start.year == date.year && start.month < date.month);
                if (start.year == date.year && entry.type == Activity.SPORT_RUNNING && entry.distance != null
                    && entry.distance >= 0) {
                    metersYear += entry.distance;
                    if (start.month == date.month) {
                        metersMonth += entry.distance;
                    }
                }
            }
            entry = history.next();
        }
        return [distanceLabel(metersMonth, coversMonth), distanceLabel(metersYear, coversYear)];
    }

    function distanceLabel(meters, covered) {
        var kilometers = (meters / 1000.0f).format(meters >= 1000000.0f ? "%.0f" : "%.1f");
        return covered ? kilometers : (meters > 0 ? "≥" + kilometers : "—");
    }
}
