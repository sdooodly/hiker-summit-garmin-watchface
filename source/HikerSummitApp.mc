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

    // The wearer changed a setting on their phone: redraw with it.
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}
