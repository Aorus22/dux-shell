import "WidgetModel.js" as WidgetModel
import qs.Modules.SurfaceWidgets
import qs.Services

SurfaceWidgetHost {
    required property var sectionContext

    // Keep primary controls synchronous. Telemetry and plugin widgets can join later.
    asynchronous: !!PluginService.pluginWidgetComponents[widgetId.split(":")[0]] || WidgetModel.needsSystemMonitor(widgetId) || widgetId === "music"

    surfaceContext: sectionContext.surfaceContext
    widgetId: widgetData.widgetId
    revealDisabled: sectionContext.editing
    editingBar: sectionContext.editing
    animatesHidden: true
    spacerSize: widgetData.size || 20
    components: sectionContext.components
    isInColumn: sectionContext.isVertical
    axis: sectionContext.axis
    section: sectionContext.section
    parentScreen: sectionContext.parentScreen
    widgetThickness: sectionContext.widgetThickness
    barThickness: sectionContext.barThickness
    barSpacing: sectionContext.barSpacing
    barConfig: sectionContext.barConfig
    blurBarWindow: sectionContext.blurBarWindow
    sectionAvailablePrimarySize: sectionContext.sectionAvailablePrimarySize
    sectionSpacing: sectionContext.widgetSpacing
    segmentRole: sectionContext.roleAt(occurrenceOrder)
    isLeftBarEdge: !isInColumn && section === "left" && sectionContext.edgeIsScreenEdge
    isRightBarEdge: !isInColumn && section === "right" && sectionContext.edgeIsScreenEdge
    isTopBarEdge: isInColumn && section === "left" && sectionContext.edgeIsScreenEdge
    isBottomBarEdge: isInColumn && section === "right" && sectionContext.edgeIsScreenEdge
    crossEdgeExtension: !isInColumn && section !== "center" ? sectionContext.crossEdgeExtension : 0
}
