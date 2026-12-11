# IMP-139: picker ergonomics: noctalia and beyond

The attach picker is super important.

Let's make it awesome.

Small ideas:

- when you attempt to attach a window that already exists in the current view (context, etc), don't silently refuse - instead, focus the existing window. That lets you easily swap it with Super+Shift+Tab for ex.
- Detach selection: an indirect helper


Big ideas:

- the actual picker needs to be pimped the fuck out. Chiefly, it'd be great to have a preview of the window as last / currently drawn - need to check what River can do for us here.
- more generally, it's probably worth probing how custom noctalia's thingo can get, and what we need to do to feed it appropriately. It should show as much data as we can get our hands on, as visually as possible.
- consider a custom noctalia plugin / chrome. Luau looks pretty decent
- noctalia bar widget: orphan tracker (count; mouse over for list; click to attach)
