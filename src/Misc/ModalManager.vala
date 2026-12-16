/*
 * Copyright 2026 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Authored by: Leonhard Kargl <leo.kargl@proton.me>
 */

public class Gala.ModalManager : Object {
    public Meta.Display display { get; construct; }

    public bool modal { get; private set; default = false; }

    private Gee.LinkedList<ModalProxy> modal_stack = new Gee.LinkedList<ModalProxy> ();

    public ModalManager (Meta.Display display) {
        Object (display: display);
    }

    public ModalProxy push_modal (Clutter.Actor actor, bool grab) {
        var proxy = new ModalProxy ();

        modal_stack.offer_head (proxy);

        if (grab) {
            proxy.grab = actor.get_stage ().grab (actor);
        }

        // modal already active
        if (modal_stack.size >= 2) {
            return proxy;
        }

        display.get_compositor ().disable_unredirect ();
        modal = true;
        return proxy;
    }

    public void pop_modal (ModalProxy proxy) {
        if (!modal_stack.remove (proxy)) {
            warning ("Attempted to remove a modal proxy that was not in the stack");
            return;
        }

        if (proxy.grab != null) {
            proxy.grab.dismiss ();
        }

        if (modal) {
            return;
        }

        modal = false;
        display.get_compositor ().enable_unredirect ();
        display.focus_default_window (display.get_current_time ());
    }

    public bool modal_proxy_valid (ModalProxy proxy) {
        return (proxy in modal_stack);
    }

    public bool is_grabbed () {
        return modal && modal_stack.peek_head ().grab != null;
    }

    public bool is_window_group_allowed (WindowGroup group) {
        return !modal || modal_stack.peek_head ().is_window_group_allowed (group);
    }

    public bool filter_action (ModalActions action) {
        return modal && modal_stack.peek_head ().filter_action (action);
    }
}
