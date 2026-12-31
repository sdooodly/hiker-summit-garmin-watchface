import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HikerSummitApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new HikerSummitView()];
    }

    // The step goal was changed in the Garmin Connect or Connect IQ app.
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}
