/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2024-2025 elementary, Inc. (https://elementary.io)
 *                         2012-2014 Tom Beckmann
 *                         2012-2014 Jacob Parker
 */

[DBus (name = "io.elementary.gala")]
public class Gala.DBus {
    private static DBus? instance;
    private static WindowManagerGala wm;

    [DBus (visible = false)]
    public static void init (
        WindowManagerGala _wm, NotificationsManager notifications_manager,
        ScreenshotManager screenshot_manager, WindowOverview window_overview
    ) {
        wm = _wm;

        Bus.own_name (
            SESSION, "io.elementary.gala.WindowDragProvider", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/io/elementary/gala/WindowDragProvider", WindowDragProvider.get_instance ());
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        var brightness_manager = new BrightnessManager (wm.get_display ());

        Bus.own_name (
            SESSION, "io.elementary.gala.BrightnessManager", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/io/elementary/gala/BrightnessManager", brightness_manager);
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "org.gnome.Shell.Brightness", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/org/gnome/Shell/Brightness", new GSDBrightnessAdapter (brightness_manager));
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "io.elementary.gala", NONE, null,
            (connection, name) => {
                if (instance == null) {
                    instance = new DBus ();
                }

                try {
                    connection.register_object ("/io/elementary/gala", instance);
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "io.elementary.gala.DesktopIntegration", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/io/elementary/gala/DesktopIntegration", new DesktopIntegration (wm, window_overview));
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "org.gnome.Shell", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/org/gnome/Shell", new DBusAccelerator (wm.get_display (), notifications_manager));
                    connection.register_object ("/org/gnome/Shell/Screenshot", screenshot_manager);
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "org.gnome.Shell.Screenshot", REPLACE, null,
            null,
            on_name_lost
        );

        Bus.own_name (
            SESSION, "org.gnome.SessionManager.EndSessionDialog", NONE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/org/gnome/SessionManager/EndSessionDialog", SessionManager.init ());
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );

        Bus.own_name (
            SESSION, "org.gnome.ScreenSaver", REPLACE, null,
            (connection, name) => {
                try {
                    connection.register_object ("/org/gnome/ScreenSaver", wm.screensaver);
                } catch (Error e) {
                    warning (e.message);
                }
            },
            on_name_lost
        );
    }

    private static void on_name_lost (GLib.DBusConnection connection, string name) {
        warning ("DBus: Lost name %s", name);
    }

    public void perform_action (ActionType type) throws DBusError, IOError {
        wm.perform_action (type);
    }
}
