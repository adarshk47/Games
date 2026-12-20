Master G app icon - the "Raja dice" (from 3.3.0).

Source of truth: tools/icon/make_icon.py (SVG drawn with headless Edge/Chrome).

Files here:
  app_icon.png             full icon (legacy launcher icon)
  app_icon_background.png  adaptive icon background (purple sunburst)
  app_icon_foreground.png  adaptive icon foreground (flutter_launcher_icons adds a
                           16% inset, which places the image in the 66dp safe zone)
  app_icon_monochrome.png  white shape for Android 13 themed icons
  logo_256.png             logo inside the app
Store art: store_assets/play_icon_512.png, store_assets/feature_graphic_1024x500.png

To regenerate:
  python tools/icon/make_icon.py          (in D:/gita/Games)
  dart run flutter_launcher_icons         (in puzzle_hub)
