import Toybox.Lang;
import Toybox.WatchUi;

// Told by the watch when the once-a-second updates use too much power.
class HikerSummitDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as HikerSummitView;

    function initialize(view as HikerSummitView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(powerInfo) as Void {
        _view.stopSecondsAsleep();
    }
}
