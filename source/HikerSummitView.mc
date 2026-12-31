import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Laid out for the 176 x 176, 1-bit screen of the Instinct 2X.
//
//   battery          | steps (round window)
//   mountain scene, filling from the left up to the step goal
//   HH:MM            | seconds over heart rate
//              date
//
// The scene ends at GROUND_Y, so no reading is ever drawn across it.
class HikerSummitView extends WatchUi.WatchFace {

    // Used only if the watch reports no step goal.
    private const FALLBACK_GOAL = 10000;
    // Value of the GoalSource setting that means "my own goal".
    private const GOAL_CUSTOM = 1;
    private const WHITE = Graphics.COLOR_WHITE;
    private const BLACK = Graphics.COLOR_BLACK;
    private const CLEAR = Graphics.COLOR_TRANSPARENT;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT;

    // The hiker walks from the left edge to the peak. The frame around the round
    // window reaches about 44 px from its center, so the peak sits clear of it.
    private const PEAK_X = 88;
    private const PEAK_Y = 44;
    private const GROUND_Y = 93;

    private const TIME_Y = 102;
    private const DATE_Y = 147;

    // Seconds and heart rate: the only part redrawn every second.
    private const SIDE_X = 128;
    private const SIDE_Y = 101;
    private const SIDE_W = 48;
    private const SIDE_H = 40;

    private var _ridgeX as Array<Number> = [0, 16, 30, 46, 58, 72, 88, 102, 120, 148, 176];
    private var _ridgeY as Array<Number> = [88, 82, 73, 69, 59, 56, 44, 58, 70, 82, 88];
    private var _months as Array<String> = [
        "JAN", "FEB", "MAR", "APR", "MAY", "JUN",
        "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"
    ];

    private var _timeFont;
    private var _secondsFont;
    private var _stepsFont;
    private var _stepsSmallFont;
    private var _dateFont;
    private var _statFont;
    private var _hiker;

    // Center and radius of the round window; replaced by the watch's own values.
    private var _windowX = 144;
    private var _windowY = 32;
    private var _windowR = 29;

    private var _asleep = false;
    // Whether the watch lets this face redraw the seconds while it is asleep.
    private var _secondsAsleep = false;

    function initialize() {
        WatchFace.initialize();
        _secondsAsleep = WatchUi.WatchFace has :onPartialUpdate;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFont);
        _secondsFont = WatchUi.loadResource(Rez.Fonts.SecondsFont);
        _stepsFont = WatchUi.loadResource(Rez.Fonts.StepsFont);
        _stepsSmallFont = WatchUi.loadResource(Rez.Fonts.StepsSmallFont);
        _dateFont = WatchUi.loadResource(Rez.Fonts.DateFont);
        _statFont = WatchUi.loadResource(Rez.Fonts.StatFont);
        _hiker = WatchUi.loadResource(Rez.Drawables.Hiker);

        if (WatchUi has :getSubscreen) {
            var box = WatchUi.getSubscreen();
            if (box != null) {
                _windowX = box.x + box.width / 2;
                _windowY = box.y + box.height / 2;
                _windowR = box.width / 2 - 1;
            }
        }
    }

    // Every second while awake, every minute while asleep.
    function onUpdate(dc as Graphics.Dc) as Void {
        var steps = getSteps();
        var goal = getGoal();
        var reached = steps >= goal;

        dc.clearClip();
        dc.setColor(WHITE, BLACK);
        dc.clear();

        drawBattery(dc);
        drawScene(dc, reached ? 1.0 : steps.toFloat() / goal, reached);
        drawSteps(dc, steps, reached);
        drawTime(dc);
        drawSide(dc);
        drawDate(dc);
    }

    // Every second while asleep, within a strict power limit.
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        if (!_secondsAsleep) {
            return;
        }
        dc.setClip(SIDE_X, SIDE_Y, SIDE_W, SIDE_H);
        dc.setColor(BLACK, BLACK);
        dc.fillRectangle(SIDE_X, SIDE_Y, SIDE_W, SIDE_H);
        drawSide(dc);
        dc.clearClip();
    }

    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    // The watch has stopped our once-a-second updates: hide seconds while asleep.
    function stopSecondsAsleep() as Void {
        _secondsAsleep = false;
        WatchUi.requestUpdate();
    }

    // ---- Data ----

    private function getSteps() as Number {
        var steps = ActivityMonitor.getInfo().steps;
        return steps == null ? 0 : steps;
    }

    // The goal the wearer set in this face's settings, or else the one set in
    // Garmin (which includes Garmin's automatic goal).
    private function getGoal() as Number {
        var goal = null;
        if (getSetting("GoalSource") == GOAL_CUSTOM) {
            goal = getSetting("CustomGoal");
        }
        if (goal == null || goal <= 0) {
            goal = ActivityMonitor.getInfo().stepGoal;
        }
        return (goal == null || goal <= 0) ? FALLBACK_GOAL : goal;
    }

    private function getSetting(key as String) as Number or Null {
        try {
            var value = Application.Properties.getValue(key);
            if (value instanceof Lang.Number) {
                return value;
            }
        } catch (e) {
            // Missing or unreadable setting: the caller falls back.
        }
        return null;
    }

    private function getHeartRateText() as String {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate.format("%d");
        }
        // No live reading: use the newest stored one.
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null && sample.heartRate != null
                && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return sample.heartRate.format("%d");
        }
        return "--";
    }

    // ---- Drawing ----

    private function drawBattery(dc as Graphics.Dc) as Void {
        var battery = System.getSystemStats().battery.toNumber();
        dc.setColor(WHITE, CLEAR);
        dc.drawRectangle(25, 13, 24, 13);
        dc.drawRectangle(26, 14, 22, 11);
        dc.fillRectangle(49, 17, 3, 5);
        dc.fillRectangle(29, 17, (16 * battery + 50) / 100, 5);
        dc.drawText(56, 13, _statFont, battery.format("%d") + "%", LEFT);
    }

    private function drawScene(dc as Graphics.Dc, progress as Float, reached as Boolean) as Void {
        var trailX = (progress * PEAK_X).toNumber();
        var fillX = reached ? dc.getWidth() : trailX;

        dc.setColor(WHITE, CLEAR);
        dc.setPenWidth(2);
        for (var i = 1; i < _ridgeX.size(); i++) {
            dc.drawLine(_ridgeX[i - 1], _ridgeY[i - 1], _ridgeX[i], _ridgeY[i]);
        }
        dc.setPenWidth(1);
        dc.fillRectangle(0, GROUND_Y - 2, dc.getWidth(), 2);

        // The part already climbed
        if (fillX > 0) {
            var points = [];
            for (var i = 0; i < _ridgeX.size(); i++) {
                points.add([_ridgeX[i], _ridgeY[i]]);
            }
            points.add([176, GROUND_Y - 1]);
            points.add([0, GROUND_Y - 1]);
            dc.setClip(0, 0, fillX, GROUND_Y);
            dc.fillPolygon(points);
            dc.clearClip();
        }

        var x = trailX;
        if (reached) {
            // Stand just below the flag.
            x = 66;
            dc.fillRectangle(PEAK_X - 1, 29, 2, PEAK_Y - 27);
            dc.fillPolygon([[PEAK_X, 29], [PEAK_X - 10, 33], [PEAK_X, 38]]);
        } else if (x < 14) {
            x = 14;
        } else if (x > 76) {
            // Stop short of the peak until the goal is reached.
            x = 76;
        }
        dc.drawBitmap(x - _hiker.getWidth() / 2, ridgeY(x) - _hiker.getHeight() + 3, _hiker);
    }

    // Height of the ridge at x.
    private function ridgeY(x as Number) as Number {
        for (var i = 1; i < _ridgeX.size(); i++) {
            if (x <= _ridgeX[i]) {
                var x0 = _ridgeX[i - 1];
                var y0 = _ridgeY[i - 1];
                return y0 + (_ridgeY[i] - y0) * (x - x0) / (_ridgeX[i] - x0);
            }
        }
        return _ridgeY[_ridgeY.size() - 1];
    }

    private function drawSteps(dc as Graphics.Dc, steps as Number, reached as Boolean) as Void {
        var x = _windowX;
        var y = _windowY;

        dc.setColor(WHITE, CLEAR);
        dc.fillCircle(x, y, _windowR);
        dc.setColor(BLACK, CLEAR);

        if (reached) {
            dc.fillRectangle(x - 5, y - 23, 2, 16);
            dc.fillPolygon([[x - 4, y - 23], [x + 9, y - 18], [x - 4, y - 13]]);
        } else {
            // Footprints
            dc.fillEllipse(x - 4, y - 16, 2, 4);
            dc.fillRectangle(x - 6, y - 10, 5, 3);
            dc.fillEllipse(x + 4, y - 19, 2, 4);
            dc.fillRectangle(x + 2, y - 13, 5, 3);
        }

        var font = _stepsFont;
        var top = y - 2;
        if (steps > 99999) {
            font = _statFont;
            top = y;
        } else if (steps > 9999) {
            font = _stepsSmallFont;
            top = y - 1;
        }
        dc.drawText(x, top, font, steps.format("%d"), CENTER);
    }

    // Always four digits on the 24-hour clock, such as 07:05.
    private function drawTime(dc as Graphics.Dc) as Void {
        var clock = System.getClockTime();
        dc.setColor(WHITE, CLEAR);
        dc.drawText(6, TIME_Y, _timeFont, clock.hour.format("%02d"), LEFT);
        dc.fillRectangle(62, TIME_Y + 10, 4, 5);
        dc.fillRectangle(62, TIME_Y + 23, 4, 5);
        dc.drawText(70, TIME_Y, _timeFont, clock.min.format("%02d"), LEFT);
    }

    // Seconds over heart rate, beside the time.
    private function drawSide(dc as Graphics.Dc) as Void {
        dc.setColor(WHITE, CLEAR);
        if (!_asleep || _secondsAsleep) {
            dc.drawText(SIDE_X + 1, TIME_Y, _secondsFont,
                System.getClockTime().sec.format("%02d"), LEFT);
        }
        dc.fillPolygon([
            [134, 139], [129, 133], [129, 130], [131, 128], [133, 128], [134, 130],
            [135, 128], [137, 128], [139, 130], [139, 133]
        ]);
        dc.drawText(143, 126, _statFont, getHeartRateText(), LEFT);
    }

    private function drawDate(dc as Graphics.Dc) as Void {
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.setColor(WHITE, CLEAR);
        dc.drawText(88, DATE_Y, _dateFont,
            now.day.format("%02d") + " " + _months[(now.month as Number) - 1], CENTER);
    }
}
