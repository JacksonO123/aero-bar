//@ pragma IconTheme all-icons
//@ pragma UseQApplication

import Quickshell
import "modules/aero_bar"
import "modules/aero_bar/startmenu"
import "modules/aero_bar/theme"
import "modules/aero_bar/osd"
import "modules/aero_bar/notifications"
import "modules/aero_bar/lock"
import "modules/aero_bar/polkit"
import "modules/aero_bar/peek"
import "modules/aero_bar/wallpaper"
import "modules/aero_bar/account"
import "modules/aero_bar/session"
import "modules/aero_bar/spotlight"

ShellRoot {
    Spotlight {}
    Bar {}
    BedtimeScreen {}
    StartMenu {}
    ThemeDialog {}
    WallpaperDialog {}
    AccountPictureDialog {}
    SessionEndScreen {}
    VolumeOsd {}
    NotificationPopups {}
    LockScreen {}
    AuthPrompt {}
    PeekOverlay {}
}
