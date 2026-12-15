using Toybox.Application;
using Toybox.Communications;
using Toybox.Complications;
using Toybox.Lang;
using Toybox.Time;
using Toybox.WatchUi;
using Toybox.Weather;

class YrWeather {
    private var _view;
    private var _place = "";

    function initialize(view) {
        _view = view;
    }

    function refresh() {
        var url = Application.Properties.getValue("yrProxyUrl");
        if (!(url instanceof Lang.String) || url.length() < 9 || !url.substring(0, 8).equals("https://")
            || url.find("?") != null || url.find("#") != null || url.find("@") != null) {
            finish("Set the HTTPS weather proxy URL in BookWave Companion settings.");
            return;
        }
        var observation = Weather.getCurrentConditions();
        var asOf = observation == null || observation.observationTime == null ? 0 : observation.observationTime.value();
        var age = Time.now().value() - asOf;
        if (observation == null || observation.observationLocationPosition == null || observation.observationTime == null
            || age < 0 || age > 7200) {
            finish("Sync Garmin weather for a recent location and try again.");
            return;
        }
        var name = observation.observationLocationName;
        if (name instanceof Lang.String && name.find("|") == null && name.find("\n") == null
            && name.find("\r") == null) {
            _place = BookWaveFeed.bounded(name, 36);
        }
        var coordinates = observation.observationLocationPosition.toDegrees();
        var query = {"lat" => coordinates[0].format("%.2f"), "lon" => coordinates[1].format("%.2f")};
        try {
            Communications.makeWebRequest(url, query, {
                :method => Communications.HTTP_REQUEST_METHOD_GET,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            }, method(:onWeather));
        } catch (unavailable) {
            finish("Yr weather unavailable. Check the phone connection.");
        }
    }

    function onWeather(code as Lang.Number, data as Lang.Dictionary or Lang.String or Toybox.PersistedContent.Iterator or Null) as Void {
        if (code != 200 || !(data instanceof Lang.Dictionary)) {
            finish("Yr weather unavailable. Check the proxy and phone connection.");
            return;
        }
        var temperature = data["temperatureC"];
        var asOf = data["asOf"];
        var now = Time.now().value();
        if (data["v"] != 1 || !(temperature instanceof Lang.Number) || temperature < -80 || temperature > 80
            || !(asOf instanceof Lang.Number) || asOf <= 0 || asOf > now || now - asOf > 7200) {
            finish("The weather proxy returned an invalid or expired reading.");
            return;
        }
        var value = "YR1|" + asOf.toString() + "|" + temperature.toString() + "|" + _place;
        try {
            Complications.updateComplication(1, {:value => value});
            finish("Yr weather sent to Mileage First.");
        } catch (unavailable) {
            finish("The watch could not publish Yr weather.");
        }
    }

    function finish(message) {
        _view.text = message;
        _view.page = 0;
        WatchUi.requestUpdate();
    }
}
