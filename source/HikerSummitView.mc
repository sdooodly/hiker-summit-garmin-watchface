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
// The mountain fills from the left as steps approach the goal, and anything
// drawn on it flips from white on black to black on white.
class HikerSummitView extends WatchUi.WatchFace {

    // Used only if the watch reports no step goal.
    private const FALLBACK_GOAL = 10000;
    // Value of the GoalSource setting that means "my own goal".
    private const GOAL_CUSTOM = 1;
    private const WHITE = Graphics.COLOR_WHITE;
    private const BLACK = Graphics.COLOR_BLACK;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER;
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT;

    // The hiker walks from the left edge to the peak. The frame around the round
    // window reaches about 44 px from its center, so the peak sits clear of it.
    private const PEAK_X = 90;
    private const PEAK_Y = 48;

    private var _ridgeX as Array<Number> = [0, 14, 28, 44, 58, 72, 90, 104, 122, 148, 176];
    private var _ridgeY as Array<Number> = [114, 105, 93, 89, 74, 71, 48, 68, 78, 94, 104];
    private var _days as Array<String> = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
    private var _months as Array<String> = [
        "JAN", "FEB", "MAR", "APR", "MAY", "JUN",
        "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"
    ];

    private var _timeFont;
    private var _stepsFont;
    private var _stepsSmallFont;
    private var _dateFont;
    private var _statFont;
    private var _hiker;

    // Center and radius of the round window; replaced by the watch's own values.
    private var _moonX = 144;
    private var _moonY = 32;
    private var _moonR = 29;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFont);
        _stepsFont = WatchUi.loadResource(Rez.Fonts.StepsFont);
        _stepsSmallFont = WatchUi.loadResource(Rez.Fonts.StepsSmallFont);
        _dateFont = WatchUi.loadResource(Rez.Fonts.DateFont);
        _statFont = WatchUi.loadResource(Rez.Fonts.StatFont);
        _hiker = WatchUi.loadResource(Rez.Drawables.Hiker);

        if (WatchUi has :getSubscreen) {
            var box = WatchUi.getSubscreen();
            if (box != null) {
                _moonX = box.x + box.width / 2;
                _moonY = box.y + box.height / 2;
                _moonR = box.width / 2 - 1;
            }
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var steps = getSteps();
        var goal = getGoal();
        var reached = steps >= goal;
        var progress = reached ? 1.0 : steps.toFloat() / goal;
        var trailX = (progress * PEAK_X).toNumber();
        var fillX = reached ? dc.getWidth() : trailX;

        var time = getTimeText();
        var battery = System.getSystemStats().battery.toNumber();
        var heartRate = getHeartRateText();

        dc.clearClip();
        dc.setColor(WHITE, BLACK);
        dc.clear();

        // Still to climb: outline on black.
        if (fillX < dc.getWidth()) {
            dc.setClip(fillX, 0, dc.getWidth() - fillX, dc.getHeight());
            drawRidgeLine(dc);
            drawReadings(dc, WHITE, time, battery, heartRate);
        }

        // Already climbed: solid mountain with the readings flipped.
        if (fillX > 0) {
            dc.setClip(0, 0, fillX, dc.getHeight());
            drawMountain(dc);
            drawReadings(dc, BLACK, time, battery, heartRate);
        }
        dc.clearClip();

        drawDate(dc);
        drawHiker(dc, trailX, reached);
        drawMoon(dc, steps, reached);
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

    private function getTimeText() as String {
        var clock = System.getClockTime();
        var minutes = clock.min.format("%02d");
        if (System.getDeviceSettings().is24Hour) {
            return clock.hour.format("%02d") + ":" + minutes;
        }
        var hour = clock.hour % 12;
        if (hour == 0) {
            hour = 12;
        }
        return hour.format("%d") + ":" + minutes;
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

    private function drawRidgeLine(dc as Graphics.Dc) as Void {
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var i = 1; i < _ridgeX.size(); i++) {
            dc.drawLine(_ridgeX[i - 1], _ridgeY[i - 1], _ridgeX[i], _ridgeY[i]);
        }
        dc.setPenWidth(1);
    }

    private function drawMountain(dc as Graphics.Dc) as Void {
        var points = [];
        for (var i = 0; i < _ridgeX.size(); i++) {
            points.add([_ridgeX[i], _ridgeY[i]]);
        }
        points.add([176, 176]);
        points.add([0, 176]);
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(points);
    }

    private function drawReadings(dc as Graphics.Dc, color, time as String,
            battery as Number, heartRate as String) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(88, 109, _timeFont, time, CENTER);

        // Battery
        dc.drawRectangle(30, 155, 24, 13);
        dc.drawRectangle(31, 156, 22, 11);
        dc.fillRectangle(54, 159, 3, 5);
        dc.fillRectangle(34, 159, (16 * battery + 50) / 100, 5);
        // "100%" would touch the heart, so a full battery drops the sign.
        var batteryText = battery.format("%d") + (battery < 100 ? "%" : "");
        dc.drawText(60, 155, _statFont, batteryText, LEFT);

        // Heart rate
        dc.fillPolygon([
            [108, 169], [100, 160], [100, 156], [103, 153], [106, 153], [108, 156],
            [110, 153], [113, 153], [116, 156], [116, 160]
        ]);
        dc.drawText(120, 155, _statFont, heartRate, LEFT);
    }

    private function drawDate(dc as Graphics.Dc) as Void {
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(27, 11, _dateFont, _days[(now.day_of_week as Number) - 1], LEFT);
        dc.drawText(13, 30, _dateFont,
            now.day.format("%d") + " " + _months[(now.month as Number) - 1], LEFT);
    }

    private function drawHiker(dc as Graphics.Dc, trailX as Number, reached as Boolean) as Void {
        var x = trailX;
        if (reached) {
            // Stand just below the flag.
            x = 72;
            dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(PEAK_X - 1, 28, 2, PEAK_Y - 26);
            dc.fillPolygon([[PEAK_X, 28], [PEAK_X - 12, 33], [PEAK_X, 39]]);
        } else if (x < 14) {
            x = 14;
        } else if (x > 80) {
            // Stop short of the peak until the goal is reached.
            x = 80;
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

    private function drawMoon(dc as Graphics.Dc, steps as Number, reached as Boolean) as Void {
        var x = _moonX;
        var y = _moonY;

        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, _moonR);

        dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + 13, y + 20, 2);
        dc.fillCircle(x - 12, y + 21, 2);

        if (reached) {
            dc.fillRectangle(x - 5, y - 26, 2, 16);
            dc.fillPolygon([[x - 4, y - 26], [x + 9, y - 21], [x - 4, y - 16]]);
        } else {
            // Footprints
            dc.fillEllipse(x - 4, y - 19, 2, 4);
            dc.fillRectangle(x - 6, y - 13, 5, 3);
            dc.fillEllipse(x + 4, y - 22, 2, 4);
            dc.fillRectangle(x + 2, y - 16, 5, 3);
        }

        var font = _stepsFont;
        var top = y - 6;
        if (steps > 99999) {
            font = _statFont;
            top = y - 4;
        } else if (steps > 9999) {
            font = _stepsSmallFont;
            top = y - 4;
        }
        dc.drawText(x, top, font, steps.format("%d"), CENTER);
    }
}
