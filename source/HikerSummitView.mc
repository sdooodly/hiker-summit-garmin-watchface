import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Laid out for the 176 x 176, 1-bit screen of the Instinct 2X.
//
//   battery                      | steps (round window)
//   mountain: last 4 hours of heart rate | heart rate now
//   HH:MM                        | seconds over Body Battery
//                  date
//
// The mountain's outline is heart rate. Its fill, and the hiker, show steps: they
// move from left to right and reach the end at the step goal.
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

    // The mountain: one point every POINT_GAP px, between RIDGE_TOP and RIDGE_LOW.
    // It stops at RIDGE_W, clear of the frame around the round window.
    private const POINTS = 28;
    private const POINT_GAP = 4;
    private const RIDGE_W = 108;
    private const RIDGE_TOP = 58;
    private const RIDGE_LOW = 86;
    private const GROUND_Y = 94;
    private const HISTORY_SECONDS = 4 * 60 * 60;
    // Smallest heart rate range that fills the full height, so that a calm
    // afternoon does not look like a mountain range.
    private const MIN_RANGE = 30;

    private const TIME_Y = 102;
    private const DATE_Y = 147;

    // Heart rate now and seconds: the only part redrawn every second.
    private const LIVE_X = 116;
    private const LIVE_Y = 77;
    private const LIVE_W = 60;
    private const LIVE_H = 43;

    // The right-hand column: numbers start at COLUMN_X, icons center on ICON_X.
    private const COLUMN_X = 129;
    private const ICON_X = 166;

    private var _ridge as Array<Number> = new Array<Number>[POINTS];
    private var _bodyBattery as String = "--";
    private var _historyMinute = -1;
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

        // History changes slowly, so read it once a minute.
        var minute = System.getClockTime().min;
        if (minute != _historyMinute) {
            _historyMinute = minute;
            updateRidge();
            updateBodyBattery();
        }

        drawBattery(dc);
        drawScene(dc, reached ? 1.0 : steps.toFloat() / goal, reached);
        drawSteps(dc, steps, reached);
        drawTime(dc);
        drawLive(dc);
        drawBodyBattery(dc);
        drawDate(dc);
    }

    // Every second while asleep, within a strict power limit.
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        if (!_secondsAsleep) {
            return;
        }
        dc.setClip(LIVE_X, LIVE_Y, LIVE_W, LIVE_H);
        dc.setColor(BLACK, BLACK);
        // Heart rate, then seconds; the time's last digit lies between them.
        dc.fillRectangle(LIVE_X, LIVE_Y, LIVE_W, 19);
        dc.fillRectangle(COLUMN_X - 2, TIME_Y, LIVE_W, 18);
        drawLive(dc);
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

    private function updateBodyBattery() as Void {
        _bodyBattery = "--";
        if ((Toybox has :SensorHistory) && (SensorHistory has :getBodyBatteryHistory)) {
            var sample = SensorHistory.getBodyBatteryHistory({
                :period => 1,
                :order => SensorHistory.ORDER_NEWEST_FIRST
            }).next();
            if (sample != null && sample.data != null) {
                _bodyBattery = sample.data.toNumber().format("%02d");
            }
        }
    }

    // Turns the last four hours of heart rate into the mountain's outline.
    private function updateRidge() as Void {
        var sums = new Array<Number>[POINTS];
        var counts = new Array<Number>[POINTS];
        for (var i = 0; i < POINTS; i++) {
            sums[i] = 0;
            counts[i] = 0;
        }

        var now = Time.now().value();
        var history = ActivityMonitor.getHeartRateHistory(
            new Time.Duration(HISTORY_SECONDS), true);
        var sample = history.next();
        while (sample != null) {
            var rate = sample.heartRate;
            var when = sample.when;
            if (rate != null && when != null && rate != ActivityMonitor.INVALID_HR_SAMPLE) {
                var age = now - when.value();
                if (age >= 0 && age < HISTORY_SECONDS) {
                    // Oldest on the left, newest on the right
                    var i = POINTS - 1 - age * POINTS / HISTORY_SECONDS;
                    sums[i] += rate;
                    counts[i] += 1;
                }
            }
            sample = history.next();
        }

        var low = 999;
        var high = 0;
        var last = 0;
        for (var i = 0; i < POINTS; i++) {
            if (counts[i] > 0) {
                last = sums[i] / counts[i];
                if (last < low) { low = last; }
                if (last > high) { high = last; }
            }
            // Times with no reading carry on from the one before.
            sums[i] = last;
        }

        if (high == 0) {
            // No history yet, such as on a new watch: a plain mountain.
            for (var i = 0; i < POINTS; i++) {
                var fromPeak = i < 18 ? 18 - i : (i - 18) * 3 / 2;
                _ridge[i] = RIDGE_TOP + fromPeak * (RIDGE_LOW - RIDGE_TOP) / 18;
            }
            return;
        }

        var range = high - low;
        if (range < MIN_RANGE) {
            range = MIN_RANGE;
        }
        for (var i = 0; i < POINTS; i++) {
            // Before the first reading, stay at the foot of the mountain.
            var rate = sums[i] == 0 ? low : sums[i];
            _ridge[i] = RIDGE_LOW - (rate - low) * (RIDGE_LOW - RIDGE_TOP) / range;
        }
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
        var trailX = (progress * RIDGE_W).toNumber();
        // At the goal, fill the short slope after the last point as well.
        var fillX = reached ? RIDGE_W + 6 : trailX;

        dc.setColor(WHITE, CLEAR);
        dc.setPenWidth(2);
        for (var i = 1; i < POINTS; i++) {
            dc.drawLine((i - 1) * POINT_GAP, _ridge[i - 1], i * POINT_GAP, _ridge[i]);
        }
        dc.drawLine(RIDGE_W, _ridge[POINTS - 1], RIDGE_W + 5, GROUND_Y - 1);
        dc.setPenWidth(1);

        // The part already walked
        if (fillX > 0) {
            var points = [];
            for (var i = 0; i < POINTS; i++) {
                points.add([i * POINT_GAP, _ridge[i]]);
            }
            points.add([RIDGE_W + 5, GROUND_Y - 1]);
            points.add([0, GROUND_Y - 1]);
            dc.setClip(0, 0, fillX, GROUND_Y);
            dc.fillPolygon(points);
            dc.clearClip();
        }

        var x = trailX;
        if (reached) {
            // Flag on the highest point, with the hiker beside it.
            var top = 0;
            for (var i = 1; i < POINTS; i++) {
                if (_ridge[i] < _ridge[top]) {
                    top = i;
                }
            }
            var flagX = top * POINT_GAP;
            if (flagX < 12) {
                flagX = 12;
            } else if (flagX > 96) {
                flagX = 96;
            }
            var flagY = ridgeY(flagX) - 17;
            dc.fillRectangle(flagX - 1, flagY, 2, 19);
            dc.fillPolygon([[flagX, flagY], [flagX - 10, flagY + 4], [flagX, flagY + 9]]);
            x = flagX > 40 ? flagX - 21 : flagX + 17;
        } else if (x < 12) {
            x = 12;
        } else if (x > 92) {
            // Keep clear of the round window.
            x = 92;
        }
        dc.drawBitmap(x - _hiker.getWidth() / 2, ridgeY(x) - _hiker.getHeight() + 3, _hiker);
    }

    // Height of the ridge at x.
    private function ridgeY(x as Number) as Number {
        var i = x / POINT_GAP;
        if (i >= POINTS - 1) {
            return _ridge[POINTS - 1];
        }
        return _ridge[i] + (_ridge[i + 1] - _ridge[i]) * (x - i * POINT_GAP) / POINT_GAP;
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

    // Heart rate now, at the end of the mountain, and seconds beside the time.
    private function drawLive(dc as Graphics.Dc) as Void {
        dc.setColor(WHITE, CLEAR);
        var rate = getHeartRateText();
        // Three digits start further left, to stay clear of the heart.
        dc.drawText(rate.length() < 3 ? COLUMN_X : COLUMN_X - 12, 78, _secondsFont, rate, LEFT);
        dc.fillPolygon([
            [ICON_X, 93], [ICON_X - 5, 87], [ICON_X - 5, 84], [ICON_X - 3, 82],
            [ICON_X - 1, 82], [ICON_X, 84], [ICON_X + 1, 82], [ICON_X + 3, 82],
            [ICON_X + 5, 84], [ICON_X + 5, 87]
        ]);
        if (!_asleep || _secondsAsleep) {
            dc.drawText(COLUMN_X, TIME_Y, _secondsFont,
                System.getClockTime().sec.format("%02d"), LEFT);
        }
    }

    // Body Battery under the seconds, in the same numerals. The figure tells them apart.
    private function drawBodyBattery(dc as Graphics.Dc) as Void {
        dc.setColor(WHITE, CLEAR);
        dc.drawText(COLUMN_X, TIME_Y + 21, _secondsFont, _bodyBattery, LEFT);
        // At 100 there is no room for the figure, and no need: seconds stop at 59.
        if (_bodyBattery.length() < 3) {
            dc.fillCircle(ICON_X, TIME_Y + 24, 2);
            dc.fillRectangle(ICON_X - 3, TIME_Y + 28, 7, 5);
            dc.fillRectangle(ICON_X - 2, TIME_Y + 33, 2, 5);
            dc.fillRectangle(ICON_X + 1, TIME_Y + 33, 2, 5);
        }
    }

    private function drawDate(dc as Graphics.Dc) as Void {
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.setColor(WHITE, CLEAR);
        dc.drawText(88, DATE_Y, _dateFont,
            now.day.format("%02d") + " " + _months[(now.month as Number) - 1], CENTER);
    }
}
