# iOS Navigation and Layout Research

Date: 2026-12-06
Repository: Navegador Maluco
Target: iOS 17+, iPhone and iPad

## 1. Competitive comparison

This comparison uses official product documentation and release/help pages.

| Browser | Navigation and organization | Page tools | Privacy and protection | Relevant design ideas |
|---|---|---|---|---|
| Safari | Tab Groups, profiles, group-specific favorites, recently closed tabs, iCloud tabs | Reader, per-site text zoom, desktop website, Reading List | Privacy Report and extension-based content blockers | Keep browsing identity and groups distinct; surface site tools in the page menu |
| Firefox for iOS | Toolbar can move top/bottom; tab management and recent tabs | Reader View, find in page, page zoom, desktop site, PDF, translation, share | Enhanced Tracking Protection with per-site controls | Configurable toolbar, hide navigation chrome while scrolling, consolidate secondary actions in a menu |
| Brave for iOS | New-tab tray, private/normal separation, multi-select tabs, close or shred tabs | Playlist and browser customization | Shields, ad/tracker blocking, cookie controls and per-site settings | Make tab cleanup and private/normal switching easy to reach |

Official references:
- Apple Safari settings: https://support.apple.com/guide/iphone/customize-your-safari-settings-iphb3100d149/ios
- Apple Safari profiles: https://support.apple.com/en-mide/guide/iphone/iphd27a9ff22/ios
- Firefox toolbar: https://support.mozilla.org/en-US/kb/toolbar-firefox-ios
- Firefox menu and page tools: https://support.mozilla.org/en-US/kb/menu-firefox-ios
- Firefox browsing tools: https://support.mozilla.org/en-US/products/ios/browse
- Brave iOS tab tray: https://brave.com/whats-new/ios/
- Brave feature overview: https://support.brave.app/hc/en-us/articles/15872271230221-What-are-all-the-features-Brave-Browser-offers

## 2. Changes implemented in this branch

### Native page tools
- Find in page using WKWebView.find and WKFindConfiguration.
- Page zoom using WKWebView.pageZoom, with presets from 75% to 175%.
- Request mobile or desktop content using WKWebpagePreferences.preferredContentMode instead of relying on a spoofed user-agent string.
- Export the current page to PDF using WKWebView.createPDF.
- Share the current page using the native iOS share sheet.
- Existing Reader View, YouTube focus controls, video playback speed and per-site popup protection remain accessible.

### Navigation layout
- Replaced the crowded address row with one flexible address/search field, a dedicated Go control and a progressive-disclosure tools menu.
- Reduced the persistent bottom navigation toolbar to five frequent actions: Back, Forward, Reload/Stop, Bookmark and Tabs.
- Bottom toolbar actions have a 48-point minimum height; the address and overflow controls use 44-point minimum dimensions.
- Moved History, Favorites, Groups, Find, Reader, Desktop Site, Zoom, PDF export, Share, media controls and popup settings into clearly named menu sections.
- Removed the forced dark appearance. System semantic colors now follow iOS Light/Dark appearance.
- Layout responds to horizontal and vertical size classes: regular-width controls are centered and compact-height layouts reduce nonessential vertical padding.
- The root SwiftUI layout continues to respect the system safe area; web content is constrained to the remaining content region.

## 3. Audit of the previous layout

The previous BrowserHomeView placed the address field, Go, History, Favorites and overflow menu on one horizontal row. This competed for limited iPhone width. The lower row contained eight equally distributed icon-only actions, making hit areas and discoverability dependent on the device width. It also forced .preferredColorScheme(.dark), overriding the user's system appearance.

The revised hierarchy prioritizes the webpage and address entry. Frequent browser navigation stays visible; less frequent functions are grouped by task and progressively disclosed. This reduces horizontal crowding without removing features.

## 4. Apple platform guidance applied

Apple's Human Interface Guidelines recommend:
- Adapting to available horizontal and vertical size classes rather than hardcoding a particular device or orientation.
- Respecting safe areas and system layout guides, including hardware and system overlays.
- Supporting Dynamic Type and text expansion without clipping.
- Grouping related controls and using progressive disclosure to avoid overwhelming the initial interface.
- Using toolbars for actions on the current content; tab bars are for switching between top-level app sections.
- Keeping navigation recognizable as the available window size changes.

References:
- Layout: https://developer.apple.com/design/human-interface-guidelines/layout
- Tab bars: https://developer.apple.com/design/human-interface-guidelines/tab-bars

## 5. WebKit implementation references

- WKWebView: https://developer.apple.com/documentation/webkit/wkwebview
- Find configuration: https://developer.apple.com/documentation/webkit/wkfindconfiguration
- Page zoom: https://developer.apple.com/documentation/webkit/wkwebview/pagezoom
- PDF export: https://developer.apple.com/documentation/webkit/wkwebview/createpdf(configuration:completionhandler:)

The app currently targets iOS 17. The selected page tools are available through WebKit APIs compatible with that deployment target.

## 6. Deliberately not copied yet

- A full Brave-style ad/tracker blocker: this needs a maintained filter source, careful WebKit content-rule compilation, per-site exceptions and false-positive testing. A short hardcoded domain list would not provide equivalent protection.
- Cross-device tab/history sync: requires a deliberate iCloud or account-backed sync design and conflict/privacy handling.
- Browser extensions: iOS extension support is constrained by Apple's Safari Web Extension model and is not equivalent to unrestricted desktop extensions.
- Built-in translation: the Translation framework has newer OS requirements than this app's iOS 17 deployment target; adding it without a compatible fallback would break the supported baseline.
- Automatic toolbar hiding on scroll: should be implemented only with gesture/scroll-state testing to avoid hiding controls during form input, accessibility navigation or horizontal page gestures.

## 7. Validation matrix

The GitHub Actions iOS workflow compiles the simulator target. A successful compile does not replace visual QA on actual device classes. The following cases remain the visual acceptance matrix:
- Small and large iPhones, portrait and landscape.
- iPad compact and regular window widths.
- Light and Dark appearance.
- Default and largest Dynamic Type sizes.
- Software keyboard open while editing the address and find fields.
- Safe-area behavior around the status bar, Dynamic Island and home indicator.
- Long URLs, translated/long labels and large tab counts.
- Find, desktop/mobile mode, zoom, share sheet and PDF export on real web pages.

