import Toybox.Application;
import Toybox.WatchUi;

class HikerSummitApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new HikerSummitView()];
    }
}
