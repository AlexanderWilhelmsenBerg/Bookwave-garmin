using Toybox.Application;
using Toybox.Background;
using Toybox.WatchUi;

(:background)
class MileageApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        try {
            if (!Background.getPhoneAppMessageEventRegistered()) {
                Background.registerForPhoneAppMessageEvent();
            }
        } catch (unavailable) {
            // The face can still display watch metrics and protected complications.
        }
        return [new MileageView()];
    }

    function getServiceDelegate() {
        return [new FacePhoneProgressService()];
    }

    function onBackgroundData(data) {
        if (data == true) {
            WatchUi.requestUpdate();
        }
    }

    function getSettingsView() {
        var menu = new WatchUi.Menu2({:title => "Mileage First"});
        menu.addItem(new WatchUi.ToggleMenuItem("Preview sample readings", null, :preview,
            Application.Properties.getValue("previewMode") == true, {}));
        return [menu, new PreviewSettings()];
    }

    function onSettingsChanged() {
        WatchUi.requestUpdate();
    }
}

class PreviewSettings extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        Application.Properties.setValue("previewMode", (item as WatchUi.ToggleMenuItem).isEnabled());
        WatchUi.requestUpdate();
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
