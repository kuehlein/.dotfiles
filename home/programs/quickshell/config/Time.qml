pragma Singleton

import Quickshell
import QtQuick

import ".."

Singleton {
    id: root
    // Win95 taskbar clock, time only. 12-hour ("1:45 PM") by default; honors the
    // militaryTimeClockFormat setting for 24-hour ("13:45").
    readonly property string time: {
        Qt.formatDateTime(clock.date, Config.settings.militaryTimeClockFormat ? "HH:mm" : "h:mm AP");
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}
