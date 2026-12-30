--!strict

local Design = require("../vendor/compose/src/design/types")
local Types = require("./types")

local TYPES: { [string]: Design.FieldType } = {
	boolean = "boolean",
	choice = "choice",
	color = "color",
	content = "content",
	datatype = "datatype",
	event = "event",
	node = "node",
	number = "number",
	string = "string",
	value = "value",
}
local FIELDS = [[
boolean:::
choice:::aboveIcon,belowIcon,inset
choice:::accent,success,warning,danger
choice:::all,top
choice:::all,windowed
choice:::always,atLargestDetent
choice:::always,hover
choice:::auto,ltr,rtl
choice:::automatic,adaptive,bottom,side,center
choice:::automatic,always
choice:::automatic,floating
choice:::automatic,hidden
choice:::automatic,inline
choice:::automatic,inset
choice:::automatic,menu,sheet
choice:::automatic,narrow,wide
choice:::automatic,pill,underline,none,mark
choice:::automatic,row,stacked
choice:::automatic,sidebarAdaptable,collapsible
choice:::automatic,topBar,sidebar
choice:::automatic,topBar,sidebar,bottomBar,bottomBarCompact,none
choice:::automatic,visible,hidden
choice:::back,root,close,content,empty
choice:::bar,circular,gauge,spinner
choice:::below,above,leading,trailing,topLeading,topTrailing
choice:::besideIcon,belowIcon
choice:::both,radial,angular,none
choice:::bounded,direction
choice:::box,circle,line
choice:::caption,label,body,heading,title,control,strong,numeral
choice:::card,media
choice:::clamp,hide
choice:::close,back,root,stay
choice:::content,secondary,accent
choice:::count,ellipsis
choice:::dark,light,none
choice:::default,cancel
choice:::default,cancel,destructive,onIndicator
choice:::default,pixelated
choice:::device,band,edge
choice:::dialog,fullScreen
choice:::dismiss,none
choice:::donut,top-left,top-right,bottom-left,bottom-right
choice:::dot,ring,square,dash
choice:::ease,spring
choice:::end,middle
choice:::end,none
choice:::even,compass
choice:::fan,ring
choice:::fill,hug
choice:::fit,crop
choice:::fit,fill,crop,stretch,tile,slice
choice:::footer,overlay
choice:::grouped,compact,integer,duration
choice:::hit,thumb,inline
choice:::horizontal,vertical
choice:::idle,always,fixed
choice:::info,success,warning,error
choice:::info,success,warning,error,danger,accent,neutral,contrast
choice:::information,warning,critical
choice:::inline,affixed
choice:::key,index
choice:::leading,center,trailing
choice:::leading,trailing
choice:::left,right
choice:::ltr,rtl
choice:::match,fit
choice:::native,none
choice:::neutral,info,success,warning,error,danger,accent,voice,contrast
choice:::none
choice:::none,item
choice:::none,rise
choice:::none,single,multiple
choice:::numbers,arrows,label,step
choice:::online,away,busy,offline,inExperience
choice:::pill,square
choice:::pill,square,rounded,control,panel
choice:::plain,contained,divided,outline
choice:::primary,secondary
choice:::pulse,sweep
choice:::rect,circle
choice:::replace,expand
choice:::required,optional
choice:::row,column
choice:::secondary,content
choice:::selection,impact,success,warning,error
choice:::sheet,popover
choice:::single,range
choice:::stack,row
choice:::stacked,inline
choice:::stacked,spread
choice:::standard,emphasis
choice:::standard,icon
choice:::standard,none
choice:::standard,status,utility
choice:::standard,strong
choice:::start,center,end
choice:::start,center,end,spaceBetween,spaceAround,spaceEvenly
choice:::start,center,end,stretch
choice:::start,end
choice:::straight,arc
choice:::strip,content
choice:::surface,panel,pane
choice:::text,number,toggle,menu
choice:::titleAndIcon,titleOnly,iconOnly
choice:::top,bottom
choice:::top,bottom,leading,trailing
choice:::top,bottom,left,right
choice:::topLeft,top,topRight,left,center,right,bottomLeft,bottom,bottomRight,topbar,action
choice:::trailing,bottom
choice:::up,down,none
choice:::vertical,horizontal
choice:::visible,clip,grow
choice:::wedges,buttons
choice:::x,y
choice:::x,y,xy
choice:::xsmall,compact,regular,large
choice::number:caption,label,body,heading,title,control,strong,numeral
choice::number:caption,label,body,heading,title,control,strong,numeral,fit
choice::number:cards
choice::number:fill
choice::number:fill,hug
choice::number:fit
choice::number:narrow,regular,wide
choice::number:pill,square,control,panel
choice::number:square,rounded,capsule
choice::number:xs,s,m,l,xl
color:::
content:::
datatype:Enum.ApplyStrokeMode::
datatype:Enum.AspectType::
datatype:Enum.AutomaticSize::
datatype:Enum.BorderMode::
datatype:Enum.BorderStrokePosition::
datatype:Enum.ButtonStyle::
datatype:Enum.DominantAxis::
datatype:Enum.ElasticBehavior::
datatype:Enum.FillDirection::
datatype:Enum.Font::
datatype:Enum.FrameStyle::
datatype:Enum.GradientTileMode::
datatype:Enum.GradientType::
datatype:Enum.HorizontalAlignment::
datatype:Enum.InputSink::
datatype:Enum.ItemLineAlignment::
datatype:Enum.KeyCode::
datatype:Enum.LineJoinMode::
datatype:Enum.NormalId::
datatype:Enum.ResamplerMode::
datatype:Enum.ScaleType::
datatype:Enum.ScrollBarInset::
datatype:Enum.ScrollingDirection::
datatype:Enum.SelectionBehavior::
datatype:Enum.SizeConstraint::
datatype:Enum.SortOrder::
datatype:Enum.StartCorner::
datatype:Enum.StrokeSizingMode::
datatype:Enum.SurfaceGuiSizingMode::
datatype:Enum.TextDirection::
datatype:Enum.TextTruncate::
datatype:Enum.TextXAlignment::
datatype:Enum.TextYAlignment::
datatype:Enum.UIFlexAlignment::
datatype:Enum.UIFlexMode::
datatype:Enum.VerticalAlignment::
datatype:Enum.VerticalScrollBarPosition::
datatype:Enum.ZIndexBehavior::
datatype:Font::
datatype:Rect::
datatype:UDim2::
datatype:UDim::
datatype:Vector2::
datatype:Vector3::
event:::
node:::
number:::
string:::
value:::
]]
local HOST = [[
BillboardGui + 1:Active,AlwaysOnTop,Archivable,AutoLocalize,ClipsDescendants,Enabled,ResetOnSpawn,Sandboxed,SelectionGroup 153:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 167:ZIndexBehavior 170:Size 172:SizeOffset 173:ExtentsOffset,ExtentsOffsetWorldSpace,StudsOffset,StudsOffsetWorldSpace 176:Brightness,DistanceStep,LightInfluence,MaxDistance
_Gui + 1:Active,Archivable,AutoLocalize,ClipsDescendants,Interactable,Sandboxed,Selectable,SelectionGroup,Visible 128:BackgroundColor3,BorderColor3 132:AutomaticSize 133:BorderMode 144:InputSink 153:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 154:SizeConstraint 170:Position,Size 172:AnchorPoint 176:BackgroundTransparency,BorderSizePixel,LayoutOrder,Rotation,SelectionOrder,ZIndex
CanvasGroup +_Gui 128:GroupColor3 176:GroupTransparency
Frame +_Gui 140:Style
ImageLabel +_Gui 128:ImageColor3 149:ResampleMode 150:ScaleType 169:SliceCenter 170:TileSize 172:ImageRectOffset,ImageRectSize 176:ImageTransparency,SliceScale 177:Image
ImageButton +ImageLabel 1:AutoButtonColor,Modal,Selected 135:Style 177:HoverImage,PressedImage
ScrollingFrame +_Gui 1:ScrollingEnabled 128:ScrollBarImageColor3 132:AutomaticCanvasSize 137:ElasticBehavior 151:HorizontalScrollBarInset,VerticalScrollBarInset 152:ScrollingDirection 166:VerticalScrollBarPosition 170:CanvasSize 172:CanvasPosition 176:ScrollBarImageTransparency,ScrollBarThickness 177:BottomImage,MidImage,TopImage
SurfaceGui + 1:Active,AlwaysOnTop,Archivable,AutoLocalize,ClipsDescendants,Enabled,ResetOnSpawn,Sandboxed,SelectionGroup 148:Face 153:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 158:SizingMode 167:ZIndexBehavior 172:CanvasSize 176:Brightness,LightInfluence,MaxDistance,PixelsPerStud,ToolPunchThroughDistance,ZOffset
TextLabel +_Gui 1:RichText,TextScaled,TextWrapped 128:TextColor3,TextStrokeColor3 139:Font 159:TextDirection 160:TextTruncate 161:TextXAlignment 162:TextYAlignment 168:FontFace 176:LineHeight,MaxVisibleGraphemes,TextSize,TextStrokeTransparency,TextTransparency 177:OpenTypeFeatures,Text
TextBox +TextLabel 1:ClearTextOnFocus,MultiLine,ShowNativeInput,TextEditable 128:PlaceholderColor3 176:CursorPosition,SelectionStart 177:PlaceholderText
TextButton +TextLabel 1:AutoButtonColor,Modal,Selected 135:Style
UIAspectRatioConstraint + 1:Archivable,Sandboxed 131:AspectType 136:DominantAxis 176:AspectRatio
UICorner + 1:Archivable,Sandboxed 171:BottomLeftRadius,BottomRightRadius,CornerRadius,TopLeftRadius,TopRightRadius
UIFlexItem + 1:Archivable,Sandboxed 145:ItemLineAlignment 164:FlexMode 176:GrowRatio,ShrinkRatio
UIGradient + 1:Archivable,Enabled,Sandboxed 141:TileMode 142:Type 172:Offset 176:Rotation,Scale 178:Color,Transparency
UIGridLayout + 1:Archivable,Sandboxed 138:FillDirection 143:HorizontalAlignment 155:SortOrder 156:StartCorner 165:VerticalAlignment 170:CellPadding,CellSize 176:FillDirectionMaxCells
UIListLayout + 1:Archivable,Sandboxed,Wraps 138:FillDirection 143:HorizontalAlignment 145:ItemLineAlignment 155:SortOrder 163:HorizontalFlex,VerticalFlex 165:VerticalAlignment 171:Padding
UIPadding + 1:Archivable,Sandboxed 171:PaddingBottom,PaddingLeft,PaddingRight,PaddingTop
UIScale + 1:Archivable,Sandboxed 176:Scale
UISizeConstraint + 1:Archivable,Sandboxed 172:MaxSize,MinSize
UIStroke + 1:Archivable,Enabled,Sandboxed 128:Color 130:ApplyStrokeMode 134:BorderStrokePosition 147:LineJoinMode 157:StrokeSizingMode 171:BorderOffset 176:Thickness,Transparency,ZIndex
ViewportFrame +_Gui 128:Ambient,ImageColor3,LightColor 173:LightDirection 176:ImageTransparency
]]
local CONTROLS = [[
AdaptiveStack +Frame 98:distribute 99:align 115:axis 122:height,width 176:grow,maxHeight,maxWidth 177:gap,padding
Alert +Frame 41:surface 60:severity 176:maxWidth,padding 177:icon 178:error,isPresented,item,message,presenting,suppression,title,transition
AsyncImage +Frame 1:dimmed 174:onStatus 177:failureLabel,image,source 178:imageProperties,loader
Avatar +TextButton 1:backplate,presenceMark 75:presence 93:form 117:controlSize 174:onActivate,onStatus 176:diameter,userId 177:background,icon,image,name,presenceLabel 178:loader
AvatarGroup +Frame 35:overflow 91:layout 93:form 117:controlSize 174:onOverflow 176:diameter,max 177:overflowLabel 178:items
Badge +TextLabel 64:iconPosition 69:status 95:appearance 117:controlSize 126:corners 177:icon,label,name
Button +TextButton 1:busy,disabled,disclose,enabled,pop,selected 7:underline 37:dialogAction 38:role 51:imageFraming 55:target 76:corners 81:shape 86:haptic 117:controlSize 118:textSize 129:glyph 146:shortcut 174:onActivate,onPointerCancel,onPointerDown,onPointerUp 176:charges,grow,imageAspectRatio,repeatDelay,repeatInterval 177:appearance,caption,compactLabel,help,hint,icon,image,label,name,subtitle,trailingIcon 178:cooldown,row,shortcutHint
ButtonGuide +Frame 117:controlSize 178:entries,inputs
Callout +Frame 1:closeButton,featureUsed,isPresented,seen 63:align 70:tail 107:edge 174:onHide,onRetire,onShow 175:anchor 176:afterSessions,priority,sessions 177:dismissLabel,title 178:actions,content,media,steps
Card +Frame 1:enabled 10:reveal 31:ringTarget 51:imageFraming 89:layout 129:artwork 174:onActivate 176:imageAspectRatio 177:caption,glyph,image,plate,title 178:badges,controls,menu,primaryAction
CellEditor +Frame 1:busy,enabled 104:editor 174:onChange 176:max,min,step 177:editLabel,label 178:draft,editing,options,value
CollapsibleView +TextButton 1:busy,disabled,disclose,dismissButton,enabled,outsideDismiss,pop,selected 37:dialogAction 38:role 51:imageFraming 55:target 76:corners 81:shape 86:haptic 117:controlSize 118:textSize 129:glyph 146:shortcut 174:onActivate,onPointerCancel,onPointerDown,onPointerUp 176:imageAspectRatio,repeatDelay,repeatInterval 177:appearance,help,hint,icon,image,initialFocus,label,name,subtitle,trailingIcon 178:content,expanded,row
ColorPicker +Frame 1:allowEmpty,draft,enabled,isPresented,readOnly 13:style 76:corners 83:requiredMark 117:controlSize 128:value 174:onAlphaChange,onChange,onCommit,onDismiss,onPresentedChange,onRemoveSwatch,onSaveSwatch 176:alpha 177:appearance,errorText,hint,label,placeholder 178:modes,swatches
ComboBox +Frame 1:commitOnFocusLost,enabled 174:onChange 177:placeholder 178:options,text,value
Composition +Frame 1:passive,topbar 67:rows 177:gap,padding
DateTimePicker +Frame 1:draft,enabled,isPresented,readOnly,time 13:style 76:corners 83:requiredMark 88:selection 117:controlSize 174:onChange,onCommit,onDismiss,onPresentedChange,onRangeChange,onRangeCommit 176:hourCycle,minuteStep,weekStart 177:appearance,errorText,hint,label,placeholder 178:locale,max,min,presets,range,referenceDate,value
Dialog +Frame 1:closeButton,contentSelectable,isPresented 14:presentation 16:width 18:actionLayout 36:scrim 121:bodyHeight 174:onDismiss,onPresentedChange 177:actionLabel,title 178:actions,hero
DiegeticScreen - 1:interactive,retainScene 172:bounds 174:onUnavailable 176:fieldOfView 177:motion 178:camera,isPresented,layers,surface
DisclosureGroup +Frame 1:enabled 64:chevronPosition 78:appearance 118:textSize 127:indent 174:onToggle 177:description,icon,label 178:content,expanded
Divider +Frame 56:orientation 96:appearance 115:axis 177:thickness
ErrorBoundary +Frame 122:height,width 174:onError 176:maxWidth
Flash +Frame 80:mode 128:color 175:target 176:progress
Grid +Frame 1:fitItems 84:flow 97:align 122:height,width 176:aspectRatio,cellHeight,columns,grow,maxWidth,minCellWidth 177:gap,padding,rowGap
Group +CanvasGroup 122:height,width 125:corners 176:groupTransparency,grow,maxWidth 177:padding
HStack +Frame 1:wrap 69:status 98:distribute 99:align 103:surface 108:tail 122:height,width 125:corners 176:grow,maxHeight,maxWidth 177:accessibleLabel,gap,padding,plate 178:ground
Image +ImageLabel 39:resample 52:scaleMode 81:shape 121:height,width 128:tint 176:aspectRatio,sliceScale 177:image 178:paintRect,sliceCenter,tileSize
Label +Frame 59:iconRole 64:iconPosition 105:presentation 118:textSize 176:grow,maxWidth,minWidth 177:gap,icon,iconSize,title
Menu +Frame 1:closeButton,disclosure,enabled 15:presentation 97:align 107:edge 129:trigger 174:onClose,onOpen 176:maxHeight,width 177:backLabel,label 178:isPresented,items,query,triggers
NavBar +Frame 30:titleSize 103:surface 174:onBack 176:gap,padding 177:backLabel,title 178:center,leading
NavigationSplitView +Frame 1:alwaysShowResizeHandle,detailVisible,resizable 115:axis 176:compactHeight,compactWidth,maxSidebarHeight,maxSidebarWidth,minDetailHeight,minDetailWidth,minSidebarHeight,minSidebarWidth 177:backLabel,detailLabel 178:compactBack,detail,preferredCompactColumn,sidebar,sidebarHeight,sidebarWidth,transition
NavigationStack +Frame 12:chrome 177:backLabel 178:destinations,path,root,transition
Notice +Frame 58:severity 61:placement 92:appearance 117:controlSize 174:onDismiss 177:icon,message,title 178:actions
Outline +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 120:itemSize 174:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 176:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 177:scrollReset 178:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
PageView +Frame 1:controls,indicatorInset,indicators,scrollWheel,summary 53:indicatorPlacement 176:autoAdvanceSeconds 178:pages,selection
Pagination +Frame 1:enabled,hasNext,hasPrevious,showFirstLast 66:direction 74:form 117:controlSize 174:onChange 176:boundaryCount,grow,page,pageCount,siblingCount 178:controls
Path +Frame 1:closed 34:role 128:tint 176:height,width 177:thickness 178:points
Popover +Frame 1:closeButton,isPresented,modal,tail 42:cancelPolicy 87:compact 97:align 107:edge 174:onDismiss,onPresentedChange 176:crossOffset,gap,maxHeight,maxWidth 177:title 178:source,trigger
ProgressView +Frame 1:needle,showValue 3:role 24:presentation 117:controlSize 176:diameter,max,min,segments,sweep,thickness,value 177:endLabel,label 178:trail
RadialMenu +Frame 1:captions,centerPassThrough,enabled,launcher,transition 23:center 25:captionPlacement 27:contentFit 28:gestureSelection 33:completion 36:scrim 43:preset 48:distribution 49:expansion 57:follow 68:buttonSurface 82:navigation 114:appearance 124:ringWidth 129:centerContent 174:onClose,onOpen 176:clearance,iconSize 177:centerLabel,icon,label 178:anchor,holdAction,isPresented,items,skin
Region +Frame 1:leading,mayDrop,plate,reveal,trailing 109:zone 176:rank 177:icon,label 178:form
RowActions +Frame 1:editing,enabled,fullSwipe,reducedMotion,swipeEnabled 110:actionPlacement 129:content 174:onOpenChange 176:actionWidth 178:coordinator,leading,open,trailing
Screen +Frame 40:chrome 98:distribute 99:align 103:surface 122:height,width 176:maxWidth 177:gap,padding 178:ground
ScrollView +ScrollingFrame 98:distribute 99:align 116:axis 122:height,width 176:grow,maxHeight,maxWidth 177:gap,padding
Sheet +Frame 1:headerVisible,interactiveDismissDisabled,isPresented 6:scrollPolicy 9:placement 16:width 18:actionLayout 22:dragIndicator 36:scrim 65:edge 94:contentInset 100:guideAlignment 174:onPresentedChange 177:closeButton,detent,title 178:actions,detents,guide,header,hero,transition
Skeleton +Frame 29:form 77:corners 117:controlSize 176:lines
Spacer +Frame 177:minLength
SpatialGrid +Frame 176:cellSize,columns,gap,rows 178:drop,from
SplitButton +Frame 1:busy,enabled 146:shortcut 174:onActivate 177:label,menuLabel 178:items
Stage +ViewportFrame 1:lazy 176:fieldOfView 178:camera
Stat +Frame 54:format 69:status 79:tier 90:layout 103:surface 176:decimals 177:icon,label,prefix,suffix,value
StatusIndicator +TextLabel 1:cutout 44:form 69:status 117:controlSize 176:count,diameter,max 177:name
StepIndicator +Frame 1:enabled 50:sizing 117:controlSize 174:onSelect 177:current,listLabel 178:controls,steps
TabView +Frame 1:enabled,iconOnly,restoreFocus,restoreScroll 2:indicatorPlacement 4:retention 11:track 17:indicator 19:style 20:sidebarPreference 21:placement 26:labelPlacement 102:shoulderNavigation 117:controlSize 123:textSize 174:onChange 176:railWidth 178:customization,sections,selection,sidebarExpanded,tabs,transition
Table +Frame 1:alternatingRows,autoFocus,autoscroll,deletable,editing,header,measure,recycle,reducedMotion,reorderable,restoreFocus,scrolls,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 73:selectionMode 112:direction 174:onActivate,onCellChange,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange,onSortChange,onWidthsChange 176:followThreshold,gap,headerHeight,indent,itemSize,maxRetained,overscan 178:children,collectionId,columns,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,rowDeletable,selectable,selection,selectionFrom,sort,status,widths
Text +TextLabel 1:disclose,rich,wrap 8:direction 30:textRole 46:truncate 85:role 97:textAlign 119:textSize 128:tint 176:grow,lines,maxWidth,minWidth 177:text 178:reveal
Timer +TextLabel 1:hours 8:direction 30:textRole 97:textAlign 174:onComplete 176:deadline,start 178:controls
Toast +Frame 1:closeButton,fade,isPresented 50:width 106:position 174:onDismiss,onPresentedChange 176:duration,priority,readFloor 177:icon,key,message 178:action,reading
Travel +Frame 1:lift 45:motion 101:path 129:content 174:onLanded,onStarted 175:destination 176:transparency
Typewriter +TextLabel 1:disclose,rich,wrap 8:direction 30:textRole 46:truncate 85:role 97:textAlign 119:textSize 128:tint 174:onRevealed 176:grow,lines,maxWidth,minWidth 177:text 178:controls,reveal
VStack +Frame 1:wrap 69:status 98:distribute 99:align 103:surface 108:tail 122:height,width 125:corners 176:grow,maxHeight,maxWidth 177:accessibleLabel,gap,padding,plate 178:ground
ViewThatFits +Frame 122:height,width 176:maxWidth
VirtualGrid +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 120:itemSize 174:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 176:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 177:scrollReset 178:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
VirtualList +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 120:itemSize 174:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 176:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 177:scrollReset 178:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
Vote +Frame 1:enabled,readOnly 111:value 117:controlSize 174:onChange 177:summary 178:controls
WorldMarker +Frame 1:arrow 32:edge 177:margin 178:anchor
ZStack +Frame 97:alignH,alignV 122:height,width 125:corners 176:grow,maxHeight,maxWidth 177:accessibleLabel,padding 178:ground
ZoomView +ScrollingFrame 1:enabled,followTransition 129:content 172:contentSize,focus 175:preferredSelection 176:doubleTapZoom,maxZoom,minZoom 178:controls,zoom
]]

local fields: { Types.DerivedField } = {}
for line in string.gmatch(FIELDS, "[^\n]+") do
	local parts = string.split(line, ":")
	table.insert(fields, {
		type = assert(TYPES[parts[1]], line),
		datatype = if parts[2] ~= "" then parts[2] else nil,
		also = if parts[3] ~= "" then string.split(parts[3], ",") else nil,
		options = if parts[4] ~= "" then string.split(parts[4], ",") else nil,
	})
end

local function decode(
	source: string,
	bases: { [string]: { [string]: Types.DerivedField } }
): { [string]: Types.DerivedKind }
	local kinds: { [string]: Types.DerivedKind } = {}
	for line in string.gmatch(source, "[^\n]+") do
		local name, children, base, rest = string.match(line, "^(%S+) ([+-])(%S*) ?(.*)$")
		assert(name and base and rest, line)
		local own: { [string]: Types.DerivedField } = if base == "" then {} else table.clone(bases[base])
		for code, keys in string.gmatch(rest, "(%d+):(%S+)") do
			for _, key in string.split(assert(keys), ",") do
				own[key] = assert(fields[assert(tonumber(code))], line)
			end
		end
		bases[name] = bases[name] or own
		kinds[name] = { children = children == "+", fields = own }
	end
	return kinds
end

local host = decode(HOST, {})
local bases: { [string]: { [string]: Types.DerivedField } } = {}
for name, kind in host do
	bases[name] = kind.fields
end
host._Gui = nil

local derived: Types.Derived = { controls = decode(CONTROLS, bases), host = host }

return derived
