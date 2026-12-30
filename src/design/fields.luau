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
choice::number:automatic,narrow,wide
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
BillboardGui + 1:Active,AlwaysOnTop,Archivable,AutoLocalize,ClipsDescendants,Enabled,ResetOnSpawn,Sandboxed,SelectionGroup 154:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 168:ZIndexBehavior 171:Size 173:SizeOffset 174:ExtentsOffset,ExtentsOffsetWorldSpace,StudsOffset,StudsOffsetWorldSpace 177:Brightness,DistanceStep,LightInfluence,MaxDistance
_Gui + 1:Active,Archivable,AutoLocalize,ClipsDescendants,Interactable,Sandboxed,Selectable,SelectionGroup,Visible 129:BackgroundColor3,BorderColor3 133:AutomaticSize 134:BorderMode 145:InputSink 154:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 155:SizeConstraint 171:Position,Size 173:AnchorPoint 177:BackgroundTransparency,BorderSizePixel,LayoutOrder,Rotation,SelectionOrder,ZIndex
CanvasGroup +_Gui 129:GroupColor3 177:GroupTransparency
Frame +_Gui 141:Style
ImageLabel +_Gui 129:ImageColor3 150:ResampleMode 151:ScaleType 170:SliceCenter 171:TileSize 173:ImageRectOffset,ImageRectSize 177:ImageTransparency,SliceScale 178:Image
ImageButton +ImageLabel 1:AutoButtonColor,Modal,Selected 136:Style 178:HoverImage,PressedImage
ScrollingFrame +_Gui 1:ScrollingEnabled 129:ScrollBarImageColor3 133:AutomaticCanvasSize 138:ElasticBehavior 152:HorizontalScrollBarInset,VerticalScrollBarInset 153:ScrollingDirection 167:VerticalScrollBarPosition 171:CanvasSize 173:CanvasPosition 177:ScrollBarImageTransparency,ScrollBarThickness 178:BottomImage,MidImage,TopImage
SurfaceGui + 1:Active,AlwaysOnTop,Archivable,AutoLocalize,ClipsDescendants,Enabled,ResetOnSpawn,Sandboxed,SelectionGroup 149:Face 154:SelectionBehaviorDown,SelectionBehaviorLeft,SelectionBehaviorRight,SelectionBehaviorUp 159:SizingMode 168:ZIndexBehavior 173:CanvasSize 177:Brightness,LightInfluence,MaxDistance,PixelsPerStud,ToolPunchThroughDistance,ZOffset
TextLabel +_Gui 1:RichText,TextScaled,TextWrapped 129:TextColor3,TextStrokeColor3 140:Font 160:TextDirection 161:TextTruncate 162:TextXAlignment 163:TextYAlignment 169:FontFace 177:LineHeight,MaxVisibleGraphemes,TextSize,TextStrokeTransparency,TextTransparency 178:OpenTypeFeatures,Text
TextBox +TextLabel 1:ClearTextOnFocus,MultiLine,ShowNativeInput,TextEditable 129:PlaceholderColor3 177:CursorPosition,SelectionStart 178:PlaceholderText
TextButton +TextLabel 1:AutoButtonColor,Modal,Selected 136:Style
UIAspectRatioConstraint + 1:Archivable,Sandboxed 132:AspectType 137:DominantAxis 177:AspectRatio
UICorner + 1:Archivable,Sandboxed 172:BottomLeftRadius,BottomRightRadius,CornerRadius,TopLeftRadius,TopRightRadius
UIFlexItem + 1:Archivable,Sandboxed 146:ItemLineAlignment 165:FlexMode 177:GrowRatio,ShrinkRatio
UIGradient + 1:Archivable,Enabled,Sandboxed 142:TileMode 143:Type 173:Offset 177:Rotation,Scale 179:Color,Transparency
UIGridLayout + 1:Archivable,Sandboxed 139:FillDirection 144:HorizontalAlignment 156:SortOrder 157:StartCorner 166:VerticalAlignment 171:CellPadding,CellSize 177:FillDirectionMaxCells
UIListLayout + 1:Archivable,Sandboxed,Wraps 139:FillDirection 144:HorizontalAlignment 146:ItemLineAlignment 156:SortOrder 164:HorizontalFlex,VerticalFlex 166:VerticalAlignment 172:Padding
UIPadding + 1:Archivable,Sandboxed 172:PaddingBottom,PaddingLeft,PaddingRight,PaddingTop
UIScale + 1:Archivable,Sandboxed 177:Scale
UISizeConstraint + 1:Archivable,Sandboxed 173:MaxSize,MinSize
UIStroke + 1:Archivable,Enabled,Sandboxed 129:Color 131:ApplyStrokeMode 135:BorderStrokePosition 148:LineJoinMode 158:StrokeSizingMode 172:BorderOffset 177:Thickness,Transparency,ZIndex
ViewportFrame +_Gui 129:Ambient,ImageColor3,LightColor 174:LightDirection 177:ImageTransparency
]]
local CONTROLS = [[
AdaptiveStack +Frame 98:distribute 99:align 115:axis 123:height,width 177:grow,maxHeight,maxWidth 178:gap,padding
Alert +Frame 41:surface 60:severity 177:maxWidth,padding 178:icon 179:error,isPresented,item,message,presenting,suppression,title,transition
AsyncImage +Frame 1:dimmed 175:onStatus 178:failureLabel,image,source 179:imageProperties,loader
Avatar +TextButton 1:backplate,presenceMark 75:presence 93:form 117:controlSize 175:onActivate,onStatus 177:diameter,userId 178:background,icon,image,name,presenceLabel 179:loader
AvatarGroup +Frame 35:overflow 91:layout 93:form 117:controlSize 175:onOverflow 177:diameter,max 178:overflowLabel 179:items
Badge +TextLabel 64:iconPosition 69:status 95:appearance 117:controlSize 127:corners 178:icon,label,name
Button +TextButton 1:busy,disabled,disclose,enabled,pop,selected 7:underline 37:dialogAction 38:role 51:imageFraming 55:target 76:corners 81:shape 86:haptic 117:controlSize 119:textSize 130:glyph 147:shortcut 175:onActivate,onPointerCancel,onPointerDown,onPointerUp 177:charges,grow,imageAspectRatio,repeatDelay,repeatInterval 178:appearance,caption,compactLabel,help,hint,icon,image,label,name,subtitle,trailingIcon 179:cooldown,row,shortcutHint
ButtonGuide +Frame 117:controlSize 179:entries,inputs
Callout +Frame 1:closeButton,featureUsed,isPresented,seen 63:align 70:tail 107:edge 175:onHide,onRetire,onShow 176:anchor 177:afterSessions,priority,sessions 178:dismissLabel,title 179:actions,content,media,steps
Card +Frame 1:enabled 10:reveal 31:ringTarget 51:imageFraming 89:layout 130:artwork 175:onActivate 177:imageAspectRatio 178:caption,glyph,image,plate,title 179:badges,controls,menu,primaryAction
CellEditor +Frame 1:busy,enabled 104:editor 175:onChange 177:max,min,step 178:editLabel,label 179:draft,editing,options,value
CollapsibleView +TextButton 1:busy,disabled,disclose,dismissButton,enabled,outsideDismiss,pop,selected 37:dialogAction 38:role 51:imageFraming 55:target 76:corners 81:shape 86:haptic 117:controlSize 119:textSize 130:glyph 147:shortcut 175:onActivate,onPointerCancel,onPointerDown,onPointerUp 177:imageAspectRatio,repeatDelay,repeatInterval 178:appearance,help,hint,icon,image,initialFocus,label,name,subtitle,trailingIcon 179:content,expanded,row
ColorPicker +Frame 1:allowEmpty,draft,enabled,isPresented,readOnly 13:style 76:corners 83:requiredMark 117:controlSize 129:value 175:onAlphaChange,onChange,onCommit,onDismiss,onPresentedChange,onRemoveSwatch,onSaveSwatch 177:alpha 178:appearance,errorText,hint,label,placeholder 179:modes,swatches
ComboBox +Frame 1:commitOnFocusLost,enabled 175:onChange 178:placeholder 179:options,text,value
Composition +Frame 1:passive,topbar 67:rows 178:gap,padding
DateTimePicker +Frame 1:draft,enabled,isPresented,readOnly,time 13:style 76:corners 83:requiredMark 88:selection 117:controlSize 175:onChange,onCommit,onDismiss,onPresentedChange,onRangeChange,onRangeCommit 177:hourCycle,minuteStep,weekStart 178:appearance,errorText,hint,label,placeholder 179:locale,max,min,presets,range,referenceDate,value
Dialog +Frame 1:closeButton,contentSelectable,isPresented 14:presentation 18:actionLayout 36:scrim 97:align 118:width 122:bodyHeight 175:onDismiss,onPresentedChange 178:actionLabel,title 179:actions,hero
DiegeticScreen - 1:interactive,retainScene 173:bounds 175:onUnavailable 177:fieldOfView 178:motion 179:camera,isPresented,layers,surface
DisclosureGroup +Frame 1:enabled 64:chevronPosition 78:appearance 119:textSize 128:indent 175:onToggle 178:description,icon,label 179:content,expanded
Divider +Frame 56:orientation 96:appearance 115:axis 178:thickness
ErrorBoundary +Frame 123:height,width 175:onError 177:maxWidth
Flash +Frame 80:mode 129:color 176:target 177:progress
Grid +Frame 1:fitItems 84:flow 97:align 123:height,width 177:aspectRatio,cellHeight,columns,grow,maxWidth,minCellWidth 178:gap,padding,rowGap
Group +CanvasGroup 123:height,width 126:corners 177:groupTransparency,grow,maxWidth 178:padding
HStack +Frame 1:wrap 69:status 98:distribute 99:align 103:surface 108:tail 123:height,width 126:corners 177:grow,maxHeight,maxWidth 178:accessibleLabel,gap,padding,plate 179:ground
Image +ImageLabel 39:resample 52:scaleMode 81:shape 122:height,width 129:tint 177:aspectRatio,sliceScale 178:image 179:paintRect,sliceCenter,tileSize
Label +Frame 59:iconRole 64:iconPosition 105:presentation 119:textSize 177:grow,maxWidth,minWidth 178:gap,icon,iconSize,title
Menu +Frame 1:closeButton,disclosure,enabled 15:presentation 97:align 107:edge 130:trigger 175:onClose,onOpen 177:maxHeight,width 178:backLabel,label 179:isPresented,items,query,triggers
NavBar +Frame 30:titleSize 103:surface 175:onBack 177:gap,padding 178:backLabel,title 179:center,leading
NavigationSplitView +Frame 1:alwaysShowResizeHandle,detailVisible,resizable 115:axis 177:compactHeight,compactWidth,maxSidebarHeight,maxSidebarWidth,minDetailHeight,minDetailWidth,minSidebarHeight,minSidebarWidth 178:backLabel,detailLabel 179:compactBack,detail,preferredCompactColumn,sidebar,sidebarHeight,sidebarWidth,transition
NavigationStack +Frame 12:chrome 178:backLabel 179:destinations,path,root,transition
Notice +Frame 58:severity 61:placement 92:appearance 117:controlSize 175:onDismiss 178:icon,message,title 179:actions
Outline +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 121:itemSize 175:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 177:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 178:scrollReset 179:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
PageView +Frame 1:controls,indicatorInset,indicators,scrollWheel,summary 53:indicatorPlacement 177:autoAdvanceSeconds 179:pages,selection
Pagination +Frame 1:enabled,hasNext,hasPrevious,showFirstLast 66:direction 74:form 117:controlSize 175:onChange 177:boundaryCount,grow,page,pageCount,siblingCount 179:controls
Path +Frame 1:closed 34:role 129:tint 177:height,width 178:thickness 179:points
Popover +Frame 1:closeButton,isPresented,modal,tail 42:cancelPolicy 87:compact 97:align 107:edge 175:onDismiss,onPresentedChange 177:crossOffset,gap,maxHeight,maxWidth 178:title 179:source,trigger
ProgressView +Frame 1:needle,showValue 3:role 24:presentation 117:controlSize 177:diameter,max,min,segments,sweep,thickness,value 178:endLabel,label 179:trail
RadialMenu +Frame 1:captions,centerPassThrough,enabled,launcher,transition 23:center 25:captionPlacement 27:contentFit 28:gestureSelection 33:completion 36:scrim 43:preset 48:distribution 49:expansion 57:follow 68:buttonSurface 82:navigation 114:appearance 125:ringWidth 130:centerContent 175:onClose,onOpen 177:clearance,iconSize 178:centerLabel,icon,label 179:anchor,holdAction,isPresented,items,skin
Region +Frame 1:leading,mayDrop,plate,reveal,trailing 109:zone 177:rank 178:icon,label 179:form
RowActions +Frame 1:editing,enabled,fullSwipe,reducedMotion,swipeEnabled 110:actionPlacement 130:content 175:onOpenChange 177:actionWidth 179:coordinator,leading,open,trailing
Screen +Frame 40:chrome 98:distribute 99:align 103:surface 123:height,width 177:maxWidth 178:gap,padding 179:ground
ScrollView +ScrollingFrame 98:distribute 99:align 116:axis 123:height,width 177:grow,maxHeight,maxWidth 178:gap,padding
Sheet +Frame 1:headerVisible,interactiveDismissDisabled,isPresented 6:scrollPolicy 9:placement 16:width 18:actionLayout 22:dragIndicator 36:scrim 65:edge 94:contentInset 100:guideAlignment 175:onPresentedChange 178:closeButton,detent,title 179:actions,detents,guide,header,hero,transition
Skeleton +Frame 29:form 77:corners 117:controlSize 177:lines
Spacer +Frame 178:minLength
SpatialGrid +Frame 177:cellSize,columns,gap,rows 179:drop,from
SplitButton +Frame 1:busy,enabled 147:shortcut 175:onActivate 178:label,menuLabel 179:items
Stage +ViewportFrame 1:lazy 177:fieldOfView 179:camera
Stat +Frame 54:format 69:status 79:tier 90:layout 103:surface 177:decimals 178:icon,label,prefix,suffix,value
StatusIndicator +TextLabel 1:cutout 44:form 69:status 117:controlSize 177:count,diameter,max 178:name
StepIndicator +Frame 1:enabled 50:sizing 117:controlSize 175:onSelect 178:current,listLabel 179:controls,steps
TabView +Frame 1:enabled,iconOnly,restoreFocus,restoreScroll 2:indicatorPlacement 4:retention 11:track 17:indicator 19:style 20:sidebarPreference 21:placement 26:labelPlacement 102:shoulderNavigation 117:controlSize 124:textSize 175:onChange 177:railWidth 179:customization,sections,selection,sidebarExpanded,tabs,transition
Table +Frame 1:alternatingRows,autoFocus,autoscroll,deletable,editing,header,measure,recycle,reducedMotion,reorderable,restoreFocus,scrolls,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 73:selectionMode 112:direction 175:onActivate,onCellChange,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange,onSortChange,onWidthsChange 177:followThreshold,gap,headerHeight,indent,itemSize,maxRetained,overscan 179:children,collectionId,columns,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,rowDeletable,selectable,selection,selectionFrom,sort,status,widths
Text +TextLabel 1:disclose,rich,wrap 8:direction 30:textRole 46:truncate 85:role 97:textAlign 120:textSize 129:tint 177:grow,lines,maxWidth,minWidth 178:text 179:reveal
Timer +TextLabel 1:hours 8:direction 30:textRole 97:textAlign 175:onComplete 177:deadline,start 179:controls
Toast +Frame 1:closeButton,fade,isPresented 50:width 106:position 175:onDismiss,onPresentedChange 177:duration,priority,readFloor 178:icon,key,message 179:action,reading
Travel +Frame 1:lift 45:motion 101:path 130:content 175:onLanded,onStarted 176:destination 177:transparency
Typewriter +TextLabel 1:disclose,rich,wrap 8:direction 30:textRole 46:truncate 85:role 97:textAlign 120:textSize 129:tint 175:onRevealed 177:grow,lines,maxWidth,minWidth 178:text 179:controls,reveal
VStack +Frame 1:wrap 69:status 98:distribute 99:align 103:surface 108:tail 123:height,width 126:corners 177:grow,maxHeight,maxWidth 178:accessibleLabel,gap,padding,plate 179:ground
ViewThatFits +Frame 123:height,width 177:maxWidth
VirtualGrid +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 121:itemSize 175:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 177:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 178:scrollReset 179:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
VirtualList +ScrollingFrame 1:autoFocus,autoscroll,deletable,editing,hug,measure,recycle,reducedMotion,reorderable,restoreFocus,selectionIndicator,wrapFocus 5:mode 47:follow 62:focusPolicy 71:snap 72:arrival 73:selectionMode 112:direction 113:contentOverflow 121:itemSize 175:onActivate,onDelete,onExpansionChange,onReachEnd,onReorder,onSelectionChange 177:columns,crossGap,followThreshold,gap,grow,indent,maxHeight,maxRetained,maxWidth,minColumnWidth,minColumns,overscan 178:scrollReset 179:cards,children,collectionId,controls,disabled,drop,expanded,focus,from,initialFocus,measured,movable,render,rowDeletable,selectable,selection,selectionFrom,slotControls,slots,status
Vote +Frame 1:enabled,readOnly 111:value 117:controlSize 175:onChange 178:summary 179:controls
WorldMarker +Frame 1:arrow 32:edge 178:margin 179:anchor
ZStack +Frame 97:alignH,alignV 123:height,width 126:corners 177:grow,maxHeight,maxWidth 178:accessibleLabel,padding 179:ground
ZoomView +ScrollingFrame 1:enabled,followTransition 130:content 173:contentSize,focus 176:preferredSelection 177:doubleTapZoom,maxZoom,minZoom 179:controls,zoom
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
