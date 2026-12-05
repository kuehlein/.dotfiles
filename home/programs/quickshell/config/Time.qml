pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root
    // Win95 taskbar clock: 12-hour, time only (e.g. "1:45 PM").
    readonly property string time: {
        Qt.formatDateTime(clock.date, "h:mm AP");
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}
