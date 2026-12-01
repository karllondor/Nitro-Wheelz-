# Reusable Godot component inventory (proposed)
| Component | Native basis | Used in | Acceptance |
|---|---|---|---|
| NWTheme + tokens | Theme, StyleBoxFlat, fonts | all | semantic tokens, existing accent choice |
| AppHeader / Back / NavigationRail / Tabs | HBox/VBox, Button, MarginContainer | menus/editors | focus and return context |
| NWButton / IconButton / Primary / Danger | Button, TextureRect icon | all | default/hover/focus/pressed/disabled; stable hit |
| Panel / SectionHeader / InfoCard | PanelContainer, Label | all | hierarchy, no clipped text |
| Selector / SwatchRow / Toggle / Slider | OptionButton, ButtonGroup, HSlider | settings/garage/lobby | existing values only |
| ConfirmDialog / Toast / ErrorBanner | modal Control / Label | files/pause/lobby | input blocked, focus restored |
| ScrollList / RecordTable / TrackCard | ScrollContainer, GridContainer | profile/records/tracks | long names, empty state, right-aligned points |
| VehiclePreview | one existing SubViewportContainer | garage/livery/tuning | reuse GLB, bounded resolution, inactive pause |
| StatsPanel / ComparisonCard | VBox + Label | garage/tuning | source/estimate/unknown, future disabled |
| PresetPalette / FutureLayerPanel | buttons/list | livery | actual autosave, no fake layer editing |
| LobbyRoster / NetworkStatus / ReadyAction | existing net callbacks + controls | multiplayer | local only, host authority |
| EditorCanvas / ToolRail / Inspector / ValidationBanner | existing editor drawing + Control | Track Builder | separate pointer routing, real validation |
| SaveToolbar / TrackTrash | native buttons/dialogs | editor/My Tracks | no silent overwrite, original layout identity |
| RaceHUD / LapCard / BankedCard / Combo | Control, labels, custom draw | all race cameras | data binding and state tests |
| MiniMap / SpeedDial / DriftAngle / Callout | custom draw/cache | race | open/closed correct, actual telemetry |
| TouchJoystick / GasPedal / BrakePedal / HBLever | existing race_touch drawing and input | mobile | no hit geometry drift, 6% lever, release |
| LoadingSurface / BusyOverlay | existing CanvasLayer/TextureRect | loading | no permanent bar, no fake progress |
| ResultsSummary / StarStrip | labels/icons | profile/results/HUD | three live; five gated |
Shared platform metrics, safe-area adapter and focus manager proposed. Use compositional scenes, not forked complete PC/mobile code. Validate against existing ui/hud_style.gd and runtime layout tests before replacing. No production implementation in design sprint.
