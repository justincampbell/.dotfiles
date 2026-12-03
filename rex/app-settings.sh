#!/bin/bash
# The Rex Mac app's settings (stored in its preferences, not init.lua). Quit Rex first, run
# this once on a new Mac, then reopen it. Refresh this list from a configured Mac with:
#   defaults read com.superlogical.rex | grep -E '^    "?(Workspace|RexApp|rex\.)'

set -euo pipefail

write() { defaults write com.superlogical.rex "$@"; }

write RexAppUpdateChannel -string 'preview'
write Workspace.activityGrouping -string 'session'
write Workspace.activityGroupingResetToPriority -bool true
write Workspace.cursorShader -string 'rainbow'
write Workspace.cursorShadersEnabled -bool true
write Workspace.darkThemeID -string 'merino-dark'
write Workspace.experiments.isAdvancedAppearanceEnabled -bool true
write Workspace.experiments.usesNewQuickSwitcher -bool true
write Workspace.inactivePaneFadeMode -string 'both'
write Workspace.interfaceStyle -string 'blendTheme'
write Workspace.lightThemeID -string 'merino-light'
write Workspace.playsProgramActivitySounds -bool false
write Workspace.quickTerminalDisplay -string 'containingPointer'
write Workspace.shellIconTheme -string 'themed'
write Workspace.showsIdleProgramsInActivity -bool true
write Workspace.showsProgramActivityDockBadge -bool false
write Workspace.showsProgramActivityNotifications -bool false
write Workspace.showsProgramStatusInTabs -bool true
write Workspace.sidebarCollapsed -bool false
write Workspace.sidebarPosition -string 'left'
write Workspace.sidebarShowsActivity -bool false
write Workspace.sidebarShowsOnlyOnlineHosts -bool false
write Workspace.tabIconColorMode -string 'always'
write Workspace.tabIconCount -int 3
write Workspace.tabIconTintMode -string 'off'
write Workspace.tabsFillAvailableSpace -bool false
write Workspace.tabStyle -string 'vertical'
write Workspace.terminalCellHeightPercent -float 0
write Workspace.terminalCopyOnSelect -bool true
write Workspace.terminalCursorBlinkIntervalMilliseconds -int 0
write Workspace.terminalCursorBlinkUsesCustomInterval -bool false
write Workspace.terminalCursorStyleForced -bool false
write Workspace.terminalCustomSchemeLinks -string 'ask'
write Workspace.terminalFontName -string 'Monaco Nerd Font'
write Workspace.terminalFontPointSize -float 20
write Workspace.terminalFontSmoothing -bool false
write Workspace.terminalImproveTextContrast -bool false
write Workspace.terminalSelectionForeground -string 'theme'
write Workspace.terminalSelectionRoundedCorners -bool true
write Workspace.terminalSmoothScrolling -bool true
write Workspace.terminalUsesDisplayP3 -bool false
write Workspace.terminalUseThemePalette -bool false
write Workspace.usesAdvancedCustomization -bool true
write Workspace.usesInactiveWindowStyles -bool true
write Workspace.usesStandardInactiveWindowPaneStyles -bool true
write rex.agents.names-sessions -bool false
