using Toybox.Application;
using Toybox.Complications;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

class MileageView extends WatchUi.WatchFace {
    const BATTERY = 0xFF3146;
    const BOOK = 0xBD91F4;
    const CHAPTER = 0x21D9DB;
    const TRACK = 0x303139;
    const MUTED = 0xB7B9C1;

    private var _asleep = false;
    private var _lastMileageAt = null;
    private var _mileageDay = -1;
    private var _mileage = ["—", "—"];
    private var _phoneFeed = null;
    private var _watchFeed = null;
    private var _yrFeed = null;
    private var _nextDiscovery = 0;

    function initialize() {
        WatchFace.initialize();
    }

    function onShow() {
        Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
        _nextDiscovery = 0;
    }

    function onComplicationChanged(id as Complications.Id) as Void {
        if (!_asleep) {
            WatchUi.requestUpdate();
        }
    }

    function onEnterSleep() {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        var now = Time.now();
        var date = Gregorian.info(now, Time.FORMAT_SHORT);
        var preview = Application.Properties.getValue("previewMode") == true;
        var clock = preview ? "07:42" : date.hour.format("%02d") + ":" + date.min.format("%02d");
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (_asleep) {
            var shift = (date.min % 4) * 3 - 4;
            text(dc, clock, dc.getWidth() / 2 + shift, dc.getHeight() / 2 - shift,
                Graphics.FONT_NUMBER_MILD, dc.getWidth() * 0.6f, MUTED);
            return;
        }
        var viewData = preview ? previewValues() : liveValues(now, date);
        render(dc, clock, preview ? "PREVIEW · MON 14 DEC  |  W51" : MileageData.dateLabel(date), viewData);
    }

    function liveValues(now, date) {
        var nowSeconds = now.value();
        if (_lastMileageAt == null || nowSeconds < _lastMileageAt || nowSeconds - _lastMileageAt >= 1800
            || date.day != _mileageDay) {
            try {
                _mileage = MileageData.runningTotals(date);
            } catch (unavailable) {
                _mileage = ["—", "—"];
            }
            _lastMileageAt = nowSeconds;
            _mileageDay = date.day;
        }
        if (nowSeconds >= _nextDiscovery) {
            discover(nowSeconds);
        }
        var nowMs = nowSeconds.toLong() * 1000l + 999l;
        var directPhone = FacePhoneProgress.current();
        var phone = directPhone == null ? MileageData.playback(read(_phoneFeed), nowMs)
            : FacePhoneProgress.visible(directPhone, nowMs);
        var playing = MileageData.selectPlayback(
            phone, MileageData.playback(read(_watchFeed), nowMs));
        var weather = MileageData.yrWeather(read(_yrFeed), nowSeconds);
        return {
            :month => _mileage[0], :year => _mileage[1], :steps => MileageData.sample(Complications.COMPLICATION_TYPE_STEPS),
            :battery => System.getSystemStats().battery, :heart => MileageData.sample(Complications.COMPLICATION_TYPE_HEART_RATE),
            :book => playing == null ? null : playing[:book], :chapter => playing == null ? null : playing[:chapter],
            :source => playing == null ? "" : (playing[:source].equals("PHONE") ? "PHONE" : "WATCH"),
            :cached => playing != null && (playing[:state].equals("unknown") || nowMs - playing[:observed] > 120000l),
            :weather => weather == null ? MileageData.garminWeather(nowSeconds) : weather
        };
    }

    function previewValues() {
        return {:month => "72.4", :year => "1,104", :steps => "6,482", :battery => 82, :heart => 146,
            :book => 64, :chapter => 28, :source => "", :cached => false, :weather => "STAVANGER · 6°C · Yr"};
    }

    // SDK exposes custom complications by discovery, then a retained id for direct reads/callbacks.
    function discover(nowSeconds) {
        var phone = null;
        var watch = null;
        var yr = null;
        var items = Complications.getComplications();
        var item = items.next();
        while (item != null) {
            var label = item.longLabel;
            if (label != null && label.equals("BookWave Phone")) {
                phone = item.complicationId;
            } else if (label != null && label.equals("BookWave Watch")) {
                watch = item.complicationId;
            } else if (label != null && label.equals("BookWave Yr Weather")) {
                yr = item.complicationId;
            } else if (label != null && label.equals("BookWave state")) {
                // v1 publishers shipped with identical labels. Their validated payload names the source.
                var legacy = MileageData.playback(item.value, nowSeconds.toLong() * 1000l + 999l);
                if (legacy != null && legacy[:source].equals("PHONE") && phone == null) {
                    phone = item.complicationId;
                } else if (legacy != null && legacy[:source].equals("GARMIN") && watch == null) {
                    watch = item.complicationId;
                }
            }
            item = items.next();
        }
        subscribe(phone, _phoneFeed);
        subscribe(watch, _watchFeed);
        subscribe(yr, _yrFeed);
        _phoneFeed = phone;
        _watchFeed = watch;
        _yrFeed = yr;
        _nextDiscovery = nowSeconds + 300;
    }

    function subscribe(id, previous) {
        if (id != null && !id.equals(previous)) {
            try {
                Complications.subscribeToUpdates(id);
            } catch (unavailable) {
                // The publisher may have been removed since discovery.
            }
        }
    }

    function read(id) {
        if (id != null) {
            try {
                return Complications.getComplication(id).value;
            } catch (unavailable) {
                return null;
            }
        }
        return null;
    }

    function render(dc, clock, date, data) {
        var size = dc.getWidth();
        var middle = size / 2;
        var quarter = (size * 0.284f).toNumber();
        var right = size - quarter;
        var rim = middle - (size * 0.018f).toNumber();
        var spacing = (size * 0.020f).toNumber();
        dc.setPenWidth((size * 0.011f).toNumber());
        var battery = data[:battery] == null ? null : data[:battery].toNumber();
        ring(dc, middle, rim, battery, BATTERY);
        ring(dc, middle, rim - spacing, data[:book], BOOK);
        ring(dc, middle, rim - 2 * spacing, data[:chapter], CHAPTER);

        var small = Graphics.FONT_XTINY;
        var large = Graphics.FONT_NUMBER_MEDIUM;
        text(dc, date, middle, size * 0.157f, small, size * 0.52f, Graphics.COLOR_WHITE);
        text(dc, data[:weather], middle, size * 0.209f, small, size * 0.61f, MUTED);
        text(dc, clock, middle, size * 0.314f, Graphics.FONT_NUMBER_HOT, size * 0.72f, Graphics.COLOR_WHITE);

        rule(dc, size, 0.408f, 0.116f);
        text(dc, data[:month], quarter, size * 0.466f, large, size * 0.32f, Graphics.COLOR_WHITE);
        text(dc, data[:year], right, size * 0.466f, large, size * 0.32f, Graphics.COLOR_WHITE);
        text(dc, "KM THIS MONTH", quarter, size * 0.522f, small, size * 0.32f, MUTED);
        text(dc, "KM THIS YEAR", right, size * 0.522f, small, size * 0.32f, MUTED);

        rule(dc, size, 0.56f, 0.116f);
        text(dc, display(data[:steps]) + " STEPS", quarter, size * 0.60f, small, size * 0.32f, Graphics.COLOR_WHITE);
        text(dc, percent(battery) + " BATTERY", right, size * 0.60f, small, size * 0.32f, Graphics.COLOR_WHITE);
        text(dc, display(data[:heart]) + " BPM", quarter, size * 0.662f, small, size * 0.32f, Graphics.COLOR_WHITE);
        text(dc, "SKIN Δ —", right, size * 0.662f, small, size * 0.32f, MUTED);

        rule(dc, size, 0.708f, 0.170f);
        text(dc, "BOOK " + percent(data[:book]), size * 0.34f, size * 0.755f, small, size * 0.29f, BOOK);
        text(dc, "CHAPTER " + percent(data[:chapter]), size * 0.645f, size * 0.755f, small, size * 0.30f, CHAPTER);
        if (data[:source].length() > 0) {
            text(dc, data[:source] + (data[:cached] ? " · CACHED" : ""), middle, size * 0.80f,
                small, size * 0.51f, MUTED);
        }
    }

    function ring(dc, center, radius, percent, color) {
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(center, center, radius);
        if (percent == null || percent <= 0) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (percent >= 100) {
            dc.drawCircle(center, center, radius);
            return;
        }
        var end = (450 - percent * 360 / 100) % 360;
        dc.drawArc(center, center, radius, Graphics.ARC_CLOCKWISE, 90, end);
    }

    function rule(dc, size, relativeHeight, inset) {
        dc.setPenWidth(1);
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(size * inset, size * relativeHeight, size * (1 - inset), size * relativeHeight);
    }

    function text(dc, value, x, y, font, maxWidth, color) {
        if (dc.getTextWidthInPixels(value, font) > maxWidth && font != Graphics.FONT_XTINY) {
            font = font == Graphics.FONT_NUMBER_HOT ? Graphics.FONT_NUMBER_MEDIUM : Graphics.FONT_SMALL;
        }
        if (dc.getTextWidthInPixels(value, font) > maxWidth) {
            font = Graphics.FONT_XTINY;
        }
        if (dc.getTextWidthInPixels(value, font) > maxWidth) {
            var shortened = value;
            while (shortened.length() > 0 && dc.getTextWidthInPixels(shortened + "…", font) > maxWidth) {
                shortened = shortened.substring(0, shortened.length() - 1);
            }
            value = shortened + "…";
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, value, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function display(value) {
        return value == null ? "—" : value.toString();
    }

    function percent(value) {
        return value == null ? "—" : value.toString() + "%";
    }
}
