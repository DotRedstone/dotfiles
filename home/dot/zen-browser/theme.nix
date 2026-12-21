# ---
# Module: Zen Browser - Theme
# Description: Zen 浏览器界面、动态配色和网页终端字体
# Scope: Home Manager
# ---

{ config, ... }: {
  programs.zen-browser.profiles.dot = {
    userChrome = ''
      @import url("file://${config.home.homeDirectory}/.cache/noctalia/zen-browser/zen-userChrome.css");

      /* 限定浏览器控件，保留网页和扩展图标自己的字体。 */
      :root, .tab-label, #urlbar-input, .urlbarView-row,
      .toolbarbutton-text, .menu-text, .menu-iconic-text, .subviewbutton {
        font-family: "Maple Mono NF", "FZYJHK B", sans-serif !important;
      }

      /* 中性底只混入少量壁纸色，选中项使用完整的容器色对。 */
      :root {
        --wd-panel: color-mix(in srgb, light-dark(#f2f3f6, #202126) 72%, var(--wd-surface, Canvas)) !important;
        --wd-raised: color-mix(in srgb, light-dark(white, #2c2d33) 80%, var(--wd-field, ButtonFace)) !important;
        --wd-inset: color-mix(in srgb, var(--wd-panel) 94%, var(--wd-fg, CanvasText)) !important;
        --zen-element-separation: 6px !important;
        --zen-native-inner-radius: 12px !important;
        --zen-main-browser-background-toolbar: var(--wd-panel) !important;
        --zen-compact-mode-toolbar-background: var(--wd-panel) !important;
        --zen-browser-content-background: var(--wd-panel) !important;
        --zen-toolbar-element-bg: var(--wd-inset) !important;
        --zen-dialog-background: var(--wd-raised) !important;
        --zen-compact-mode-toolbar-outline-color: transparent !important;
        --zen-urlbar-floating-outline-color: transparent !important;
        --zen-urlbar-floating-shadow: 0 8px 28px rgb(0 0 0 / 16%) !important;
        --wd-hover: color-mix(in srgb, var(--wd-fg, CanvasText) 8%, var(--wd-panel)) !important;
        --zen-main-browser-background: var(--wd-panel) !important;
        --zen-themed-toolbar-bg: var(--wd-panel) !important;
        --zen-colors-tertiary: var(--wd-panel) !important;
        --zen-colors-primary: var(--wd-field, ButtonFace) !important;
        --zen-primary-color: var(--wd-accent, AccentColor) !important;
        --toolbar-bgcolor: var(--wd-panel) !important;
        --toolbar-color: var(--wd-fg, CanvasText) !important;
        --toolbarbutton-icon-fill: var(--wd-muted, ButtonText) !important;
        --toolbarbutton-hover-background: var(--wd-hover) !important;
        --toolbarbutton-active-background: var(--wd-selected, SelectedItem) !important;
        --toolbar-field-color: var(--wd-fg, CanvasText) !important;
        --toolbar-field-focus-color: var(--wd-fg, CanvasText) !important;
        --sidebar-background-color: var(--wd-panel) !important;
        --sidebar-text-color: var(--wd-fg, CanvasText) !important;
        --arrowpanel-background: var(--wd-raised) !important;
        --arrowpanel-color: var(--wd-fg, CanvasText) !important;
        --tab-selected-textcolor: var(--wd-selected-fg, SelectedItemText) !important;
      }

      #zen-browser-background, #navigator-toolbox, #zen-tabbox-wrapper,
      #zen-appcontent-navbar-container, #TabsToolbar, #zen-sidebar-splitter,
      #sidebar-box, #sidebar-header {
        background: var(--wd-panel) !important;
        color: var(--wd-fg, CanvasText) !important;
        backdrop-filter: none !important;
      }
      /* Zen 紧凑模式用伪元素另画侧栏背景，窗口外角交给 Niri 裁切。 */
      .zen-browser-generic-background,
      .zen-browser-generic-background::before, .zen-browser-generic-background::after {
        background: var(--wd-panel) !important;
        outline: none !important;
        backdrop-filter: none !important;
      }
      #navigator-toolbox, #navigator-toolbox .zen-toolbar-background,
      #tabbrowser-tabpanels .browserSidebarContainer:not([zen-split]):not(.zen-glance-overlay) {
        box-shadow: none !important;
      }
      :root[zen-compact-mode="true"] #navigator-toolbox {
        border-radius: 16px !important;
      }
      .browserSidebarContainer {
        --zen-transparent-browser-background: var(--wd-panel) !important;
      }
      #navigator-toolbox toolbarbutton:not([disabled]) {
        color: var(--wd-muted, ButtonText) !important;
      }
      #navigator-toolbox toolbarbutton:is([open], [checked]):not([disabled]) {
        color: var(--wd-accent, AccentColor) !important;
      }
      .zen-current-workspace-indicator-name, #zen-current-workspace-indicator {
        color: var(--wd-muted, ButtonText) !important;
        font-weight: 500 !important;
      }

      /* 聚焦后只由外层绘制搜索面板，结果行只绘制一次选中底色。 */
      #urlbar .urlbar-background, #urlbar-background {
        background: var(--wd-inset) !important;
        border: none !important;
        outline: none !important;
        border-radius: 24px !important;
        box-shadow: none !important;
        backdrop-filter: none !important;
      }
      #urlbar-container:has(#urlbar[open][zen-floating-urlbar="true"]) {
        background: transparent !important;
      }
      #urlbar[breakout-extend], #urlbar[breakout-extend] .urlbar-background {
        border-radius: 24px !important;
      }
      #urlbar[breakout-extend] .urlbar-background {
        background: var(--wd-raised) !important;
        box-shadow: var(--zen-urlbar-floating-shadow) !important;
      }
      #urlbar-input {
        color: var(--wd-fg, CanvasText) !important;
        caret-color: var(--wd-accent, AccentColor) !important;
      }
      #urlbar-input::placeholder, #urlbar .urlbar-icon {
        color: var(--wd-muted, ButtonText) !important;
        opacity: 1 !important;
      }
      #urlbar .urlbarView-body-inner {
        border-top: none !important;
      }
      #urlbar .urlbarView-row {
        border-color: transparent !important;
        border-radius: 16px !important;
        color: var(--wd-fg, CanvasText) !important;
      }
      #urlbar .urlbarView-row-inner {
        background: transparent !important;
        box-shadow: none !important;
        border-radius: inherit !important;
      }
      #urlbar .urlbarView-row:hover {
        background: var(--wd-hover) !important;
      }
      #urlbar .urlbarView-row[selected] {
        background: var(--wd-selected, SelectedItem) !important;
        outline: none !important;
        box-shadow: none !important;
      }
      #urlbar .urlbarView-row[selected],
      #urlbar .urlbarView-row[selected] :is(.urlbarView-title, .urlbarView-url, .urlbarView-action,
          .urlbarView-title-separator, .urlbarView-title strong, .urlbarView-favicon) {
        color: var(--wd-selected-fg, SelectedItemText) !important;
      }

      /* 未选中的标签保持平面。品牌图标沿用站点原色。 */
      .tabbrowser-tab .tab-background {
        background: transparent !important;
        border: 0 !important;
        box-shadow: none !important;
        border-radius: 12px !important;
      }
      .tabbrowser-tab .tab-text {
        color: var(--wd-fg, CanvasText) !important;
      }
      .tabbrowser-tab:hover .tab-background {
        background: var(--wd-hover) !important;
      }
      .tabbrowser-tab:is([selected], [visuallyselected], [multiselected]) .tab-background {
        background: var(--wd-selected, SelectedItem) !important;
        border-radius: 24px !important;
      }
      .tabbrowser-tab:is([selected], [visuallyselected], [multiselected]) .tab-text {
        color: var(--wd-selected-fg, SelectedItemText) !important;
        font-weight: 600 !important;
      }
      #tabs-newtab-button, #vertical-tabs-newtab-button {
        color: var(--wd-fg, CanvasText) !important;
        background: color-mix(in srgb, var(--wd-accent, AccentColor) 12%, var(--wd-panel)) !important;
        border-radius: 16px !important;
        box-shadow: none !important;
      }
      :is(#tabs-newtab-button, #vertical-tabs-newtab-button):hover {
        background: color-mix(in srgb, var(--wd-accent, AccentColor) 20%, var(--wd-panel)) !important;
      }
      :is(#tabs-newtab-button, #vertical-tabs-newtab-button) .toolbarbutton-icon {
        fill: var(--wd-accent, AccentColor) !important;
      }
      /* 侧栏使用工具栏菜单，地址栏和浏览器输入框有独立的编辑菜单。排除表单下拉框。 */
      @media (forced-colors: none) {
        :is(#contentAreaContextMenu, #toolbar-context-menu, #tabContextMenu,
            #new-tab-button-popup, .new-tab-popup, #zenCreateNewPopup,
            #zenFolderActions, #zenWorkspaceMoreActions, #placesContext, #sidebar-context-menu,
            #sidebar-history-context-menu, #sidebar-bookmarks-context-menu,
            #sidebar-opentabs-context-menu, #sidebar-synced-tabs-context-menu,
            #textbox-contextmenu, .textbox-contextmenu, #sidebar-context,
            menupopup:has(> menuitem:is([command="cmd_undo"], [cmd="cmd_undo"]))) {
          &, & menupopup {
            appearance: none !important;
            --panel-background-color: var(--wd-field, Menu) !important;
            --panel-border-color: transparent !important;
            --panel-text-color: var(--wd-fg, MenuText) !important;
            --panel-border-radius: 22px !important;
            --panel-padding: 7px !important;
            min-width: 208px !important;
            --menuitem-border-radius: 11px !important;
            --menuitem-padding-block: 7px !important;
            --menuitem-padding-inline: 16px !important;
            & > :is(menu, menuitem) {
              appearance: none !important;
              color: var(--wd-fg, MenuText) !important;
              min-height: 34px !important;
              border-radius: var(--menuitem-border-radius) !important;
              &[disabled] {
                color: var(--wd-muted, GrayText) !important;
                opacity: .72 !important;
              }
              &:is([_moz-menuactive], [open="true"]):not([disabled]) {
                background: var(--wd-selected, SelectedItem) !important;
                color: var(--wd-selected-fg, SelectedItemText) !important;
              }
            }
            & > menuseparator {
              appearance: none !important;
              margin: 2px 12px !important;
              padding: 0 !important;
              border: 0 !important;
              height: 2px !important;
              background: transparent !important;
              opacity: 0 !important;
            }
          }
        }
        /* 剪贴板为空时，Zen 会插入尚无标签的禁用项。 */
        #paste-and-go[disabled]:not([label]):not([data-l10n-id]) { display: none !important; }
        #context-navigation {
          background: var(--wd-selected, SelectedItem) !important;
          color: var(--wd-selected-fg, SelectedItemText) !important;
          border-radius: 16px !important;
          margin: 0 0 3px !important;
          padding: 3px !important;
        }
        #context-navigation > menuitem {
          border-radius: 14px !important;
          padding-block: 7px !important;
        }
      }

      @media (prefers-reduced-motion: no-preference) {
        .tabbrowser-tab .tab-background, #urlbar .urlbar-background, #tabs-newtab-button {
          transition: background-color 150ms ease-out, border-radius 210ms cubic-bezier(.2, 0, 0, 1) !important;
        }
      }
    '';

    userContent = ''
      /* ==========================================================================
         Zen Browser - DMS Dynamic Content Integration
         ========================================================================== */
      @import url("file://${config.home.homeDirectory}/.cache/noctalia/zen-browser/zen-userContent.css");

      /* 复用 Matugen 的深色色板。仅覆盖 Dark Reader 动态模式的中性色，保留站点图片和品牌色。 */
      @media (prefers-color-scheme: dark) and (forced-colors: none) {
        :root[data-darkreader-mode="dynamic"][data-darkreader-scheme="dark"] {
          --wd-reader-accent: var(--primary, #cec0ec) !important;
          --wd-reader-bg: color-mix(in srgb, var(--hl_low, #25222b) 96%, var(--wd-reader-accent)) !important;
          --wd-reader-card: color-mix(in srgb, var(--wd-reader-bg) 94%, var(--text, #eae3ef)) !important;
          --darkreader-background-ffffff: var(--wd-reader-bg) !important;
          --darkreader-background-fafafa: var(--wd-reader-card) !important;
          --darkreader-background-f8f9fa: var(--wd-reader-card) !important;
          --darkreader-background-f5f5f5: var(--wd-reader-card) !important;
          --darkreader-background-f1f3f5: var(--wd-reader-card) !important;
          --darkreader-text-000000: var(--text, #eae3ef) !important;
          --darkreader-selection-background: var(--wd-reader-accent) !important;
          --darkreader-selection-text: var(--base, #211e25) !important;

          /* 限定在正文内的普通文字链接，跳过按钮和图标。 */
          & :is(p, li, article) a:any-link:not([class], [role], [style], :has(*)) {
            color: var(--wd-reader-accent) !important;
          }
        }
      }

      /* ==========================================================================
         Web Terminal & Monospace Typography Harmonization
         ========================================================================== */

      /* Ensure web terminals (JupyterLab xterm.js, etc.) use clean monospace with 0 letter-spacing */
      .xterm,
      .xterm .xterm-screen,
      .xterm .xterm-rows,
      .xterm-screen canvas,
      .jp-Terminal-body,
      .jp-Terminal {
        font-family: "Maple Mono NF", "FZYJHK B", "Sarasa Mono SC", monospace !important;
        letter-spacing: 0px !important;
      }

      /* ==========================================================================
         Bookmarks & History Sidebar Internal Document Theming
         ========================================================================== */
      @-moz-document url-prefix("chrome://browser/content/places/") {
        :root,
        body,
        page,
        tree,
        #placesViews,
        #placesList,
        #bookmarks-view,
        #historyTree {
          background-color: var(--base) !important;
          background: var(--base) !important;
          color: var(--text) !important;
          color-scheme: light dark !important;
        }
        treechildren {
          background-color: var(--base) !important;
          color: var(--text) !important;
        }
        treechildren::-moz-tree-cell-text {
          color: var(--text) !important;
        }
        treechildren::-moz-tree-cell-text(selected) {
          color: var(--primary) !important;
        }
        treechildren::-moz-tree-row(selected) {
          background-color: var(--hl_med) !important;
        }
        treechildren::-moz-tree-row(hover) {
          background-color: var(--hl_low) !important;
        }
        treechildren::-moz-tree-image {
          fill: var(--primary) !important;
        }
        #search-box {
          background-color: var(--surface) !important;
          color: var(--primary) !important;
          border: 1px solid var(--outline) !important;
        }
      }
    '';
  };
}
