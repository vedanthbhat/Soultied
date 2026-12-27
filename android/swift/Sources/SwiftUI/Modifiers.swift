import Foundation

public extension View {
    /* ---- size and place ---- */
    func padding(_ n: CGFloat) -> some View { wrap(Pad(e: EdgeInsets(top: n, leading: n, bottom: n, trailing: n))) { PadNode<Self>($0, $1) } }
    func padding(_ e: Edge.Set = .all, _ n: CGFloat? = nil) -> some View { let n = n ?? 16; return wrap(Pad(e: EdgeInsets(top: e.contains(.top) ? n : 0, leading: e.contains(.leading) ? n : 0, bottom: e.contains(.bottom) ? n : 0, trailing: e.contains(.trailing) ? n : 0))) { PadNode<Self>($0, $1) } }
    func padding(_ e: EdgeInsets) -> some View { wrap(Pad(e: e)) { PadNode<Self>($0, $1) } }
    func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { wrap(Fixed(w: width, h: height, a: alignment)) { FixedNode<Self>($0, $1) } }
    func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { wrap(Flex(minW: minWidth, idealW: idealWidth, maxW: maxWidth, minH: minHeight, idealH: idealHeight, maxH: maxHeight, a: alignment)) { FlexNode<Self>($0, $1) } }
    func fixedSize() -> some View { fixedSize(horizontal: true, vertical: true) }
    func fixedSize(horizontal: Bool, vertical: Bool) -> some View { wrap(FixSize(h: horizontal, v: vertical)) { FixSizeNode<Self>($0, $1) } }
    func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { wrap(Off(x: x, y: y)) { OffNode<Self>($0, $1) } }
    func offset(_ s: CGSize) -> some View { offset(x: s.width, y: s.height) }
    func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { position(CGPoint(x: x, y: y)) }
    func position(_ p: CGPoint) -> some View { wrap(p) { PosNode<Self>($0, $1) } }
    func aspectRatio(_ r: CGFloat? = nil, contentMode: ContentMode) -> some View { wrap(Ratio(r: r, fill: contentMode == .fill)) { RatioNode<Self>($0, $1) } }
    func aspectRatio(_ s: CGSize, contentMode: ContentMode) -> some View { aspectRatio(s.width / s.height, contentMode: contentMode) }
    func scaledToFit() -> some View { aspectRatio(nil, contentMode: .fit) }
    func scaledToFill() -> some View { aspectRatio(nil, contentMode: .fill) }
    func layoutPriority(_ p: Double) -> some View { wrap({ $0.priority = p } as (inout Traits) -> Void) { TraitNode<Self>($0, $1) } }
    func zIndex(_ z: Double) -> some View { wrap({ $0.z = z } as (inout Traits) -> Void) { TraitNode<Self>($0, $1) } }
    func gridCellColumns(_ n: Int) -> some View { wrap({ $0.columns = n } as (inout Traits) -> Void) { TraitNode<Self>($0, $1) } }
    func tag<V: Hashable>(_ v: V) -> some View { wrap({ $0.tag = AnyHashable(v) } as (inout Traits) -> Void) { TraitNode<Self>($0, $1) } }
    func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { wrap({ CGSize(width: 0, height: $0[g] - computeValue($0)) }) { GuideNode<Self>($0, $1) } }
    func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { wrap({ CGSize(width: $0[g] - computeValue($0), height: 0) }) { GuideNode<Self>($0, $1) } }
    func ignoresSafeArea(_ r: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { Group { if r == .keyboard { AnyView(self) } else { AnyView(wrap(edges) { BleedNode<Self>($0, $1) }) } } }
    func edgesIgnoringSafeArea(_ e: Edge.Set) -> some View { ignoresSafeArea(edges: e) }
    func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { SafeInset(content: self, inset: content(), bottom: edge == .bottom, gap: spacing ?? 0) }
    func safeAreaPadding(_ e: Edge.Set = .all, _ n: CGFloat? = nil) -> some View { padding(e, n) }
    func coordinateSpace(name: some Hashable) -> some View { wrap(AnyHashable(name)) { SpaceNode<Self>($0, $1) } }
    func coordinateSpace(_ n: NamedSpace) -> some View { wrap(n.n) { SpaceNode<Self>($0, $1) } }

    /* ---- in front and behind ---- */
    func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Layered(content: self, other: content(), a: alignment, front: false, bleed: false) }
    func background<V: View>(_ v: V, alignment: Alignment = .center) -> _Layered<Self, V> { _Layered(content: self, other: v, a: alignment, front: false, bleed: v is Color || v is LinearGradient) }
    @_disfavoredOverload func background<S: ShapeStyle>(_ s: S, ignoresSafeAreaEdges: Edge.Set = .all) -> some View { _Layered(content: self, other: Rectangle().fill(s), a: .center, front: false, bleed: !ignoresSafeAreaEdges.isEmpty) }
    func background<S: ShapeStyle, T: Shape>(_ s: S, in t: T, fillStyle: FillStyle = FillStyle()) -> some View { _Layered(content: self, other: t.fill(s), a: .center, front: false, bleed: false) }
    func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Layered(content: self, other: content(), a: alignment, front: true, bleed: false) }
    func overlay<V: View>(_ v: V, alignment: Alignment = .center) -> some View { _Layered(content: self, other: v, a: alignment, front: true, bleed: false) }
    func border<S: ShapeStyle>(_ s: S, width: CGFloat = 1) -> some View { overlay(Rectangle().strokeBorder(s, lineWidth: width)) }

    /* ---- looks ---- */
    func opacity(_ o: Double) -> some View { wrap(o) { FadeNode<Self>($0, $1) } }
    func hidden() -> some View { opacity(0).allowsHitTesting(false) }
    func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { wrap(Zoom(x: s, y: s, a: anchor)) { ZoomNode<Self>($0, $1) } }
    func scaleEffect(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> some View { wrap(Zoom(x: x, y: y, a: anchor)) { ZoomNode<Self>($0, $1) } }
    func scaleEffect(_ s: CGSize, anchor: UnitPoint = .center) -> some View { scaleEffect(x: s.width, y: s.height, anchor: anchor) }
    func rotationEffect(_ a: Angle, anchor: UnitPoint = .center) -> some View { wrap(Turn(a: a, p: anchor, flat: nil)) { TurnNode<Self>($0, $1) } }
    func rotation3DEffect(_ a: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, anchorZ: CGFloat = 0, perspective: CGFloat = 1) -> some View { wrap(Turn(a: a, p: anchor, flat: axis.y != 0 ? 1 : 0)) { TurnNode<Self>($0, $1) } }
    func clipped(antialiased: Bool = false) -> some View { wrap(Clip(shape: Rectangle(), plain: true)) { ClipNode<Self>($0, $1) } }
    func clipShape<S: Shape>(_ s: S, style: FillStyle = FillStyle()) -> some View { wrap(Clip(shape: s, plain: false)) { ClipNode<Self>($0, $1) } }
    func cornerRadius(_ r: CGFloat, antialiased: Bool = true) -> some View { clipShape(RoundedRectangle(cornerRadius: r)) }
    func mask<M: View>(alignment: Alignment = .center, @ViewBuilder _ m: () -> M) -> some View { Masked(content: self, mask: m(), a: alignment) }
    func mask<M: View>(_ m: M) -> some View { Masked(content: self, mask: m, a: .center) }
    func shadow(color: Color = Color(.sRGB, white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { wrap(Shade(c: color, r: radius, x: x, y: y)) { ShadeNode<Self>($0, $1) } }
    func blur(radius: CGFloat, opaque: Bool = false) -> some View { wrap(radius) { BlurNode<Self>($0, $1) } }
    func brightness(_ b: Double) -> some View { let o = b * 255; return wrap([1, 0, 0, 0, o, 0, 1, 0, 0, o, 0, 0, 1, 0, o, 0, 0, 0, 1, 0]) { ToneNode<Self>($0, $1) } }
    func saturation(_ s: Double) -> some View { let r = 0.213 * (1 - s), g = 0.715 * (1 - s), b = 0.072 * (1 - s); return wrap([r + s, g, b, 0, 0, r, g + s, b, 0, 0, r, g, b + s, 0, 0, 0, 0, 0, 1, 0]) { ToneNode<Self>($0, $1) } }
    func grayscale(_ a: Double) -> some View { saturation(1 - a) }
    func hueRotation(_ a: Angle) -> some View { let c = cos(a.radians), s = sin(a.radians); return wrap([0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0, 0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0, 0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0, 0, 0, 0, 1, 0]) { ToneNode<Self>($0, $1) } }
    func colorMultiply(_ c: Color) -> some View { wrap([c.r, 0, 0, 0, 0, 0, c.g, 0, 0, 0, 0, 0, c.b, 0, 0, 0, 0, 0, c.a, 0]) { ToneNode<Self>($0, $1) } }
    func compositingGroup() -> some View { self }
    func drawingGroup(opaque: Bool = false) -> some View { self }
    func blendMode(_ m: GraphicsContext.BlendMode) -> some View { self }

    /* ---- handed down ---- */
    func environment<V>(_ k: WritableKeyPath<EnvironmentValues, V>, _ v: V) -> some View { env { $0[keyPath: k] = v } }
    func transformEnvironment<V>(_ k: WritableKeyPath<EnvironmentValues, V>, transform: @escaping (inout V) -> Void) -> some View { env { transform(&$0[keyPath: k]) } }
    internal func env(_ f: @escaping (inout EnvironmentValues) -> Void) -> some View { wrap(f) { EnvNode<Self>($0, $1) } }
    func font(_ f: Font?) -> some View { env { $0.font = f } }
    func fontWeight(_ w: Font.Weight?) -> some View { env { if let w { $0.font = ($0.font ?? .body).weight(w) } } }
    func bold(_ on: Bool = true) -> some View { fontWeight(on ? .bold : nil) }
    func italic(_ on: Bool = true) -> some View { env { if on { $0.font = ($0.font ?? .body).italic() } } }
    func monospacedDigit() -> some View { self }
    func foregroundStyle<S: ShapeStyle>(_ s: S) -> some View { env { $0.style = AnyShapeStyle(s); $0.color = s as? Color } }
    func foregroundColor(_ c: Color?) -> some View { env { $0.color = c; $0.style = c.map { AnyShapeStyle($0) } } }
    func tint(_ c: Color?) -> some View { env { $0.tint = c } }
    func tint<S: ShapeStyle>(_ s: S?) -> some View { env { $0.tint = s as? Color } }
    func accentColor(_ c: Color?) -> some View { tint(c) }
    func lineLimit(_ n: Int?) -> some View { env { $0.lines = n } }
    func lineLimit(_ r: ClosedRange<Int>) -> some View { env { $0.lines = r.upperBound; $0.minLines = r.lowerBound } }
    func lineLimit(_ r: PartialRangeFrom<Int>) -> some View { env { $0.minLines = r.lowerBound } }
    func lineLimit(_ n: Int, reservesSpace: Bool) -> some View { env { $0.lines = n; if reservesSpace { $0.minLines = n } } }
    func multilineTextAlignment(_ a: TextAlignment) -> some View { env { $0.align = a } }
    func minimumScaleFactor(_ f: CGFloat) -> some View { env { $0.minScale = f } }
    func lineSpacing(_ s: CGFloat) -> some View { env { $0.lineGap = s } }
    func kerning(_ k: CGFloat) -> some View { env { $0.kern = k } }
    func tracking(_ k: CGFloat) -> some View { env { $0.kern = k } }
    func underline(_ on: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> some View { env { $0.underlined = on } }
    func truncationMode(_ m: Text.TruncationMode) -> some View { env { $0.truncate = m } }
    func disabled(_ off: Bool) -> some View { env { $0.isEnabled = $0.isEnabled && !off } }
    func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { env { $0.button = s } }
    func labelsHidden() -> some View { env { $0.labelsHidden = true } }
    func colorScheme(_ c: ColorScheme) -> some View { env { $0.colorScheme = c } }
    func preferredColorScheme(_ c: ColorScheme?) -> some View { self }
    func textCase(_ c: Text.Case?) -> some View { self }
    func imageScale(_ s: Image.Scale) -> some View { self }

    /* ---- text boxes ---- */
    func submitLabel(_ l: SubmitLabel) -> some View { env { $0.submit = l } }
    func onSubmit(of: SubmitTriggers = .text, _ f: @escaping () -> Void) -> some View { env { $0.onSubmit = f } }
    func keyboardType(_ k: UIKeyboardType) -> some View { env { $0.keyboard = k.rawValue } }
    func textInputAutocapitalization(_ c: TextInputAutocapitalization?) -> some View { env { $0.caps = c?.n ?? 0 } }
    func autocapitalization(_ n: Int) -> some View { self }
    func autocorrectionDisabled(_ off: Bool = true) -> some View { env { $0.autocorrect = !off } }
    func textContentType(_ t: UITextContentType?) -> some View { self }
    func textFieldStyle(_ s: PlainTextFieldStyle) -> some View { self }
    func textSelection(_ s: TextSelectability) -> some View { self }
    func scrollDismissesKeyboard(_ m: ScrollDismissesKeyboardMode) -> some View { env { $0.scrollHides = m == .interactively || m == .immediately } }
    func focused(_ b: FocusState<Bool>.Binding) -> some View { env { $0.focus = FocusWish(wants: { b.wrappedValue }, got: { b.wrappedValue = $0 }) } }
    func focused<V: Hashable>(_ b: FocusState<V?>.Binding, equals v: V) -> some View { env { $0.focus = FocusWish(wants: { b.wrappedValue == v }, got: { if $0 { b.wrappedValue = v } else if b.wrappedValue == v { b.wrappedValue = nil } }) } }

    /* ---- coming, going, changing ---- */
    func onAppear(perform f: (() -> Void)? = nil) -> some View { wrap(Life(on: f, off: nil)) { LifeNode<Self>($0, $1) } }
    func onDisappear(perform f: (() -> Void)? = nil) -> some View { wrap(Life(on: nil, off: f)) { LifeNode<Self>($0, $1) } }
    func onChange<V: Equatable>(of v: V, initial: Bool = false, _ f: @escaping (V, V) -> Void) -> some View { wrap(Watch(v: v, first: initial, f: f)) { WatchNode<Self, V>($0, $1) } }
    func onChange<V: Equatable>(of v: V, initial: Bool = false, _ f: @escaping () -> Void) -> some View { wrap(Watch(v: v, first: initial, f: { _, _ in f() })) { WatchNode<Self, V>($0, $1) } }
    func task(priority: TaskPriority = .userInitiated, _ f: @escaping @Sendable @MainActor () async -> Void) -> some View { wrap(Job(id: nil, f: f)) { JobNode<Self>($0, $1) } }
    func task<I: Equatable>(id: I, priority: TaskPriority = .userInitiated, _ f: @escaping @Sendable @MainActor () async -> Void) -> some View { wrap(Job(id: AnyHashable(Same(v: id)), f: f)) { JobNode<Self>($0, $1) } }
    func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { wrap(Animated(a: a, v: value)) { AnimNode<Self, V>($0, $1) } }
    func animation(_ a: Animation?) -> some View { self }
    func transaction(_ f: @escaping (inout Transaction) -> Void) -> some View { self }
    func transition(_ t: AnyTransition) -> some View { wrap(t) { EnterNode<Self>($0, $1) } }
    func contentTransition(_ t: ContentTransition) -> some View { self }
    func id<I: Hashable>(_ i: I) -> some View { wrap(AnyHashable(i)) { IdNode<Self>($0, $1) } }
    func onReceive<P: Listenable>(_ p: P, perform f: @escaping (P.Output) -> Void) -> some View { modifier(Receiving(p: p, f: f)) }
    func onOpenURL(perform f: @escaping (URL) -> Void) -> some View { onAppear { OpenedLinks.shared.f.append(f) } }

    /* ---- messages up ---- */
    func preference<K: PreferenceKey>(key: K.Type, value v: K.Value) -> some View { wrap(Pref<K> { _, x in let w = v; K.reduce(value: &x) { w } }) { PrefNode<Self, K>($0, $1) } }
    func anchorPreference<A, K: PreferenceKey>(key: K.Type, value s: Anchor<A>.Source, transform t: @escaping (Anchor<A>) -> K.Value) -> some View { wrap(Pref<K> { n, x in K.reduce(value: &x) { t(Anchor { [unowned n] in s.f(n) }) } }) { PrefNode<Self, K>($0, $1) } }
    func transformAnchorPreference<A, K: PreferenceKey>(key: K.Type, value s: Anchor<A>.Source, transform t: @escaping (inout K.Value, Anchor<A>) -> Void) -> some View { wrap(Pref<K> { n, x in t(&x, Anchor { [unowned n] in s.f(n) }) }) { PrefNode<Self, K>($0, $1) } }
    func onPreferenceChange<K: PreferenceKey>(_ k: K.Type, perform f: @escaping (K.Value) -> Void) -> some View where K.Value: Equatable { wrap(Hear<K>(f: f)) { HearNode<Self, K>($0, $1) } }
    func overlayPreferenceValue<K: PreferenceKey, V: View>(_ k: K.Type, alignment: Alignment = .center, @ViewBuilder _ f: @escaping (K.Value) -> V) -> some View { OverPref<Self, K, V>(content: self, f: f, a: alignment) }

    /* ---- fingers ---- */
    func onTapGesture(count: Int = 1, perform f: @escaping () -> Void) -> some View { gesture(TapGesture(count: count).onEnded { _ in f() }) }
    func onTapGesture(count: Int = 1, coordinateSpace: CoordinateSpace = .local, perform f: @escaping (CGPoint) -> Void) -> some View { gesture(SpatialTapGesture(count: count).onEnded { f($0.location) }) }
    func onLongPressGesture(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, perform f: @escaping () -> Void, onPressingChanged: ((Bool) -> Void)? = nil) -> some View { gesture(LongPressGesture(minimumDuration: minimumDuration).onEnded { _ in f() }) }
    func gesture<G: Gesture>(_ g: G, including m: GestureMask = .all) -> some View { feel(g, false, m.contains(.gesture), false) }
    func highPriorityGesture<G: Gesture>(_ g: G, including m: GestureMask = .all) -> some View { feel(g, true, m.contains(.gesture), false) }
    func simultaneousGesture<G: Gesture>(_ g: G, including m: GestureMask = .all) -> some View { feel(g, false, m.contains(.gesture), true) }
    private func feel<G: Gesture>(_ g: G, _ first: Bool, _ on: Bool, _ both: Bool) -> some View {
        wrap(Feel(hits: { n in let s = GestureSink<G.Value>(); g._hits(n, s); return both ? s.out.map { h in if case .drag(let d, _) = h.kind { return Hit(node: h.node, kind: .drag(d, simultaneous: true)) }; return h } : s.out }, first: first, on: on)) { FeelNode<Self>($0, $1) }
    }
    func contentShape<S: Shape>(_ s: S, eoFill: Bool = false) -> some View { wrap(ShapeOfTouch(shape: s)) { ContentShapeNode<Self>($0, $1) } }
    func contentShape<S: Shape>(_ k: ContentShapeKinds, _ s: S, eoFill: Bool = false) -> some View { k == .interaction ? AnyView(contentShape(s)) : AnyView(self) }
    func allowsHitTesting(_ on: Bool) -> some View { wrap(on) { PassNode<Self>($0, $1) } }
    func defersSystemGestures(on e: Edge.Set) -> some View { onAppear { Host.shared.ask("defer", "1") }.onDisappear { Host.shared.ask("defer", "0") } }
    func persistentSystemOverlays(_ v: Visibility) -> some View { self }
    func statusBarHidden(_ h: Bool = true) -> some View { onAppear { if h { Host.shared.ask("statusbar", "0") } }.onChange(of: h) { _, now in Host.shared.ask("statusbar", now ? "0" : "1") }.onDisappear { if h { Host.shared.ask("statusbar", "1") } } }
    func sensoryFeedback<T: Equatable>(_ f: SensoryFeedback, trigger: T) -> some View { onChange(of: trigger) { Host.shared.ask("buzz", "light") } }

    /* ---- scrolling ---- */
    func scrollIndicators(_ v: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { self }
    func scrollBounceBehavior(_ b: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View { self }
    func scrollDisabled(_ off: Bool) -> some View { env { $0.scrollDisabled = off } }
    func scrollClipDisabled(_ off: Bool = true) -> some View { self }
    func defaultScrollAnchor(_ a: UnitPoint?) -> some View { env { $0.scrollAnchor = a } }
    func scrollContentBackground(_ v: Visibility) -> some View { self }

    /* ---- for a screen reader ---- */
    private func say(_ f: @escaping (inout Spoken) -> Void) -> some View { wrap(f) { SayNode<Self>($0, $1) } }
    func accessibilityLabel(_ s: LocalizedStringKey) -> some View { say { $0.label = s.s } }
    @_disfavoredOverload func accessibilityLabel<S: StringProtocol>(_ s: S) -> some View { say { $0.label = String(s) } }
    func accessibilityLabel(_ t: Text) -> some View { say { $0.label = t.runs.map(\.s).joined() } }
    func accessibilityValue(_ s: LocalizedStringKey) -> some View { say { $0.value = s.s } }
    @_disfavoredOverload func accessibilityValue<S: StringProtocol>(_ s: S) -> some View { say { $0.value = String(s) } }
    func accessibilityHint(_ s: LocalizedStringKey) -> some View { say { $0.hint = s.s } }
    @_disfavoredOverload func accessibilityHint<S: StringProtocol>(_ s: S) -> some View { say { $0.hint = String(s) } }
    func accessibilityHidden(_ h: Bool) -> some View { say { $0.hidden = h } }
    func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self }
    func accessibilityAddTraits(_ t: AccessibilityTraits) -> some View { say { if t.contains(.isButton) { $0.button = true }; if t.contains(.isHeader) { $0.header = true }; if t.contains(.isSelected) { $0.selected = true } } }
    func accessibilityRemoveTraits(_ t: AccessibilityTraits) -> some View { self }
    func accessibilityAction(_ k: AccessibilityActionKind = .default, _ f: @escaping () -> Void) -> some View { self }
    func accessibilityAction(named n: LocalizedStringKey, _ f: @escaping () -> Void) -> some View { self }
    @_disfavoredOverload func accessibilityAction<S: StringProtocol>(named n: S, _ f: @escaping () -> Void) -> some View { self }
    func accessibilityAction(named n: Text, _ f: @escaping () -> Void) -> some View { self }
    func accessibilityAdjustableAction(_ f: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { self }
    func accessibilityIdentifier(_ s: String) -> some View { self }
    func accessibilitySortPriority(_ p: Double) -> some View { self }
    func accessibilityRespondsToUserInteraction(_ on: Bool = true) -> some View { self }
}
struct Same<V: Equatable>: Hashable { let v: V; func hash(into h: inout Hasher) {} }

public struct ViewDimensions { public let width: CGFloat, height: CGFloat; public subscript(_ g: VerticalAlignment) -> CGFloat { g.at(CGSize(width: width, height: height)) }; public subscript(_ g: HorizontalAlignment) -> CGFloat { g.at(CGSize(width: width, height: height)) } }
public enum SafeAreaRegions: Sendable { case all, container, keyboard }
public enum Visibility: Sendable { case automatic, visible, hidden }
public enum ScrollIndicatorVisibility: Sendable { case automatic, visible, hidden, never }
public enum ScrollBounceBehavior: Sendable { case automatic, always, basedOnSize }
public enum ScrollDismissesKeyboardMode: Sendable { case automatic, immediately, interactively, never }
public enum ContentTransition { case identity, opacity, interpolate; public static func numericText(countsDown: Bool = false) -> ContentTransition { .identity }; public static func numericText(value: Double) -> ContentTransition { .identity } }
public struct ContentShapeKinds: Equatable, Sendable { let n: Int; public static let interaction = ContentShapeKinds(n: 0), contextMenuPreview = ContentShapeKinds(n: 1), dragPreview = ContentShapeKinds(n: 2) }
public struct SubmitTriggers: Sendable { public static let text = SubmitTriggers(), search = SubmitTriggers() }
public enum SensoryFeedback: Sendable { case success, warning, error, selection, impact }
public struct TextInputAutocapitalization: Sendable { let n: Int; public static let never = TextInputAutocapitalization(n: 0), sentences = TextInputAutocapitalization(n: 1), words = TextInputAutocapitalization(n: 2), characters = TextInputAutocapitalization(n: 3) }
public enum UIKeyboardType: Int, Sendable { case `default` = 0, asciiCapable, numbersAndPunctuation, URL, numberPad, phonePad, namePhonePad, emailAddress, decimalPad }
public enum UITextContentType: Sendable { case name, nickname, emailAddress, oneTimeCode, URL, givenName }
public struct PlainTextFieldStyle: Sendable { public static let plain = PlainTextFieldStyle() }
public enum TextSelectability: Sendable { case enabled, disabled }
public enum AccessibilityChildBehavior: Sendable { case ignore, contain, combine }
public enum AccessibilityActionKind: Sendable { case `default`, escape, magicTap }
public enum AccessibilityAdjustmentDirection: Sendable { case increment, decrement }
public struct AccessibilityTraits: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let isButton = AccessibilityTraits(rawValue: 1), isHeader = AccessibilityTraits(rawValue: 2), isSelected = AccessibilityTraits(rawValue: 4), isImage = AccessibilityTraits(rawValue: 8), updatesFrequently = AccessibilityTraits(rawValue: 16), isStaticText = AccessibilityTraits(rawValue: 32), isModal = AccessibilityTraits(rawValue: 64), isLink = AccessibilityTraits(rawValue: 128), playsSound = AccessibilityTraits(rawValue: 256), startsMediaSession = AccessibilityTraits(rawValue: 512), allowsDirectInteraction = AccessibilityTraits(rawValue: 1024), isToggle = AccessibilityTraits(rawValue: 2048) }

/* ---------- listening (NotificationCenter and timers) ---------- */

@MainActor @preconcurrency public protocol Listenable { associatedtype Output; func listen(_ f: @escaping (Output) -> Void) -> () -> Void }
struct Receiving<P: Listenable>: ViewModifier { let p: P, f: (P.Output) -> Void; @State private var stop: (() -> Void)?; func body(content: Content) -> some View { content.onAppear { stop?(); stop = p.listen(f) }.onDisappear { stop?(); stop = nil } } }
public struct NotificationListener: Listenable { let n: Notification.Name; public func listen(_ f: @escaping (Notification) -> Void) -> () -> Void { let t = NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { x in nonisolated(unsafe) let x = x; MainActor.assumeIsolated { f(x) } }; return { NotificationCenter.default.removeObserver(t) } } }
public extension NotificationCenter { func publisher(for n: Notification.Name, object: AnyObject? = nil) -> NotificationListener { NotificationListener(n: n) } }
@MainActor public final class OpenedLinks { public static let shared = OpenedLinks(); var f: [(URL) -> Void] = []; public func open(_ u: URL) { f.forEach { $0(u) } } }

/* ---------- things that come up over the screen ---------- */

@MainActor protocol Overlaid: AnyObject { func set(_ size: CGSize); func paintOver(_ d: Pen); func find(_ p: CGPoint, _ h: inout [Hit]); func back(); var going: Bool { get }; var full: Bool { get }; var top: CGFloat { get }; func holds(_ n: Node) -> Bool; var settled: Bool { get } }
struct Sheet<S> { var on: Bool; var content: () -> S; var off: () -> Void; var gone: (() -> Void)?; var full: Bool }
public enum PresentationDetent: Hashable, Sendable { case medium, large, height(CGFloat), fraction(CGFloat) }
@MainActor final class SheetInfo { var detents: Set<PresentationDetent> = [.large], stuck = false, clear: Color?, corner: CGFloat = 14, grip = true }
struct SheetInfoKey: EnvironmentKey { static var defaultValue: SheetInfo? { nil } }

@MainActor final class SheetNode<C: View, S: View>: CNode<C, Sheet<S>>, Overlaid, DragTarget {
    var box: [Node] = [], move = Moving(0), info = SheetInfo(), going = false, pull: CGFloat = 0, rect = CGRect.zero
    var full: Bool { k.full }
    override var leaves: [Node] { kids.first?.leaves ?? [] }
    override func setup() { if k.on { root.after.append { [weak self] in self?.show() } } }
    override func changed(_ o: Sheet<S>) { if k.on, !o.on || going { show() } else if !k.on, o.on { hide() } else if k.on { refresh() } }
    override func refresh() { if k.on, let b = box.first { b.sync(watching { k.content() }, under) } }
    private var under: EnvironmentValues { var e = root.env; e.custom = env.custom; e.openURL = env.openURL; e.dismissAction = { [weak self] in self?.k.off() }; e[SheetInfoKey.self] = info; e.insets = k.full ? root.safe : EdgeInsets(bottom: root.safe.bottom); return e }
    private func show() {
        guard box.isEmpty || going else { return }
        going = false; pull = 0
        if box.isEmpty { box = [root.make(watching { k.content() }, Seat(root: root, parent: self, env: under))] }
        root.over.removeAll { $0 === self }; root.over.append(self)
        move = root.quiet ? Moving(1) : Moving(from: move.value(root.now), to: 1, .spring(response: 0.42, dampingFraction: 1), Mem.now); root.poke()
    }
    private func hide() { guard !box.isEmpty, !going else { return }; going = true; move = Moving(from: move.value(Mem.now), to: 0, .easeIn(duration: 0.24), Mem.now); root.poke() }
    private func finish() { box.forEach { $0.vanish() }; box = []; going = false; root.over.removeAll { $0 === self }; if let f = k.gone { root.after.append(f) } }
    override func onGone() { box.forEach { $0.vanish() }; box = []; root.over.removeAll { $0 === self } }
    func set(_ z: CGSize) {
        let s = root.safe; box.forEach { $0.forget() }
        if k.full { rect = CGRect(origin: .zero, size: z) } else {
            let top = s.top + 10, all = z.height - top; var h = all
            for d in info.detents { switch d { case .large: h = all; case .medium: h = min(h, z.height * 0.5); case .height(let x): h = min(all, x + s.bottom); case .fraction(let f): h = min(all, z.height * f) } }
            if info.detents.contains(.large) { h = all }
            rect = CGRect(x: 0, y: z.height - h, width: z.width, height: h)
        }
        let e = k.full ? s : EdgeInsets(bottom: s.bottom), inner = CGRect(x: 0, y: e.top, width: rect.width, height: rect.height - e.h), q = ProposedViewSize(inner.size)
        for l in box.flatMap(\.leaves) { let w = l.size(q); l.place(CGRect(x: (inner.width - w.width) / 2, y: inner.minY + (k.full || w.height > inner.height ? (inner.height - w.height) / 2 : 0), width: w.width, height: w.height), q) }
    }
    override var isLayout: Bool { true }
    override func toParent(_ p: CGPoint) -> CGPoint { p }
    var top: CGFloat { rect.minY + pull }
    func holds(_ n: Node) -> Bool { box.contains { $0 === n } }
    var settled: Bool { !going && !box.isEmpty && !move.live(root.now) }
    func paintOver(_ d: Pen) {
        let a = move.value(root.now); if move.live(root.now) { root.moving = true } else if going { root.after.append { [weak self] in self?.finish() }; root.moving = true; return }
        let z = root.size, y = top + (z.height - rect.minY) * (1 - a)
        if !k.full { d.fill(rect: CGRect(origin: .zero, size: z), Color(0, 0, 0, 0.45 * max(0, min(1, a)) * Double(max(0, 1 - pull / max(1, rect.height)))), CGRect(origin: .zero, size: z)) }
        d.push(0, y); if !k.full { d.save(); d.clip(Path(roundedRect: CGRect(x: 0, y: 0, width: rect.width, height: rect.height + 40), cornerRadius: info.corner)); d.fill(rect: CGRect(x: 0, y: 0, width: rect.width, height: rect.height + 40), info.clear ?? Color(0.98, 0.95, 0.9), .zero) }
        for l in box.flatMap(\.leaves) { l.paint(d) }
        if !k.full { d.pop() }; d.pop()
    }
    func find(_ p: CGPoint, _ h: inout [Hit]) {
        guard !going else { h.append(Hit(node: self, kind: .block)); return }
        if p.y < top { h.append(Hit(node: self, kind: .tap(1) { [weak self] _ in if self?.info.stuck == false { self?.k.off() } })); return }
        let q = CGPoint(x: p.x, y: p.y - top); for l in box.flatMap(\.leaves).reversed() { if l.hit(l.fromParent(q), &h) { break } }
        if !k.full, !info.stuck { h.append(Hit(node: self, kind: .drag(self, simultaneous: false))) }
        h.append(Hit(node: self, kind: .block))
    }
    var least: CGFloat { 10 }
    func moved(_ v: DragGesture.Value) { pull = max(0, v.translation.height); root.poke() }
    func ended(_ v: DragGesture.Value, _ c: Bool) { if !c, v.predictedEndTranslation.height > min(180, rect.height * 0.4) { let y = pull; pull = 0; move = Moving(from: 1 - Double(y / max(1, root.size.height - rect.minY)), to: 1, .linear(duration: 0.01), Mem.now); k.off() } else { pull = 0 }; root.poke() }
    func back() { if !info.stuck { k.off() } }
}
public extension View {
    func sheet<S: View>(isPresented b: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> S) -> some View { wrap(Sheet(on: b.wrappedValue, content: content, off: { b.wrappedValue = false }, gone: onDismiss, full: false)) { SheetNode<Self, S>($0, $1) } }
    func fullScreenCover<S: View>(isPresented b: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> S) -> some View { wrap(Sheet(on: b.wrappedValue, content: content, off: { b.wrappedValue = false }, gone: onDismiss, full: true)) { SheetNode<Self, S>($0, $1) } }
    func sheet<I: Identifiable, S: View>(item b: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> S) -> some View { let i = Kept(b.wrappedValue); return wrap(Sheet(on: b.wrappedValue != nil, content: { i.v.map { content($0) } }, off: { b.wrappedValue = nil }, gone: onDismiss, full: false)) { SheetNode<Self, S?>($0, $1) } }
    func fullScreenCover<I: Identifiable, S: View>(item b: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> S) -> some View { let i = Kept(b.wrappedValue); return wrap(Sheet(on: b.wrappedValue != nil, content: { i.v.map { content($0) } }, off: { b.wrappedValue = nil }, gone: onDismiss, full: true)) { SheetNode<Self, S?>($0, $1) } }
    private func info(_ f: @escaping (SheetInfo) -> Void) -> some View { env { if let i = $0[SheetInfoKey.self] { MainActor.assumeIsolated { f(i) } } } }
    func presentationDetents(_ d: Set<PresentationDetent>) -> some View { info { $0.detents = d } }
    func presentationDragIndicator(_ v: Visibility) -> some View { info { $0.grip = v != .hidden } }
    /// (a blur of what's behind, on an iPhone; a see-through dark here)
    func presentationBackground<B: View>(alignment: Alignment = .center, @ViewBuilder _ b: () -> B) -> some View { info { $0.clear = Color(0.13, 0.09, 0.08, 0.72) } }
    func presentationBackground<S: ShapeStyle>(_ s: S) -> some View { info { $0.clear = s as? Color } }
    func presentationCornerRadius(_ r: CGFloat?) -> some View { info { $0.corner = r ?? 14 } }
    func interactiveDismissDisabled(_ off: Bool = true) -> some View { info { $0.stuck = off } }

    func confirmationDialog<A: View>(_ t: LocalizedStringKey, isPresented b: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: @escaping () -> A) -> some View { modifier(Asking(title: t.s, on: b, message: nil, actions: { AnyView(actions()) })) }
    func confirmationDialog<A: View, M: View>(_ t: LocalizedStringKey, isPresented b: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View { modifier(Asking(title: t.s, on: b, message: { AnyView(message()) }, actions: { AnyView(actions()) })) }
    @_disfavoredOverload func confirmationDialog<S: StringProtocol, A: View>(_ t: S, isPresented b: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: @escaping () -> A) -> some View { modifier(Asking(title: String(t), on: b, message: nil, actions: { AnyView(actions()) })) }
    @_disfavoredOverload func confirmationDialog<S: StringProtocol, A: View, M: View>(_ t: S, isPresented b: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View { modifier(Asking(title: String(t), on: b, message: { AnyView(message()) }, actions: { AnyView(actions()) })) }
    func alert<A: View>(_ t: LocalizedStringKey, isPresented b: Binding<Bool>, @ViewBuilder actions: @escaping () -> A) -> some View { modifier(Asking(title: t.s, on: b, message: nil, actions: { AnyView(actions()) })) }
    func alert<A: View, M: View>(_ t: LocalizedStringKey, isPresented b: Binding<Bool>, @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View { modifier(Asking(title: t.s, on: b, message: { AnyView(message()) }, actions: { AnyView(actions()) })) }
    func contextMenu<M: View>(@ViewBuilder menuItems: @escaping () -> M) -> some View { modifier(Held(items: { AnyView(menuItems()) })) }
    func contextMenu<M: View, P: View>(@ViewBuilder menuItems: @escaping () -> M, @ViewBuilder preview: () -> P) -> some View { modifier(Held(items: { AnyView(menuItems()) })) }
}
final class Kept<T> { let v: T?; init(_ v: T?) { self.v = v } }

/// Android's own way of asking: a list of choices the phone shows, from the buttons given
@MainActor enum Choices {
    static var waiting: [Int: ([MenuButton], () -> Void)] = [:], next = 1
    static func read(_ v: AnyView, _ root: Root) -> [MenuButton] {
        let n = root.make(v, Seat(root: root, parent: nil, env: root.env)); var out: [MenuButton] = []
        func words(_ x: Node) -> String { (x as? TextNode).map { $0.t.runs.map(\.s).joined() } ?? x.kids.map(words).filter { !$0.isEmpty }.joined(separator: " ") }
        func walk(_ x: Node) { if let b = x as? any MenuItem { out.append(MenuButton(title: words(x), role: b.itemRole, on: b.live, action: { b.fire() })); return }; x.kids.forEach(walk) }
        walk(n); let keep = n; _ = keep; held.append(n); return out
    }
    static var held: [Node] = []
    static func ask(_ title: String, _ message: String, _ b: [MenuButton], _ done: @escaping () -> Void) {
        let id = next; next += 1; waiting[id] = (b, done)
        let j: [String: Any] = ["id": id, "title": title, "message": message, "items": b.map { ["title": $0.title, "role": $0.role?.n ?? -1, "on": $0.on] as [String: Any] }]
        if let d = try? JSONSerialization.data(withJSONObject: j), let s = String(data: d, encoding: .utf8) { Host.shared.ask("choose", s) }
    }
    static func chosen(_ id: Int, _ i: Int) { guard let (b, done) = waiting.removeValue(forKey: id) else { return }; done(); if b.indices.contains(i) { b[i].action() }; held = [] }
}
@MainActor protocol MenuItem: PressTarget { var itemRole: ButtonRole? { get } }
extension ButtonNode: MenuItem { var itemRole: ButtonRole? { v.role } }
struct Asking: ViewModifier {
    let title: String, on: Binding<Bool>, message: (() -> AnyView)?, actions: () -> AnyView
    func body(content: Content) -> some View { content.background(RootReader<AnyView>({ (r: Root) -> AnyView in AnyView(EmptyView().onChange(of: on.wrappedValue, initial: true) { (_: Bool, y: Bool) in if y { ask(r) } }) })) }
    private func ask(_ r: Root) { let m = message.map { Choices.say($0(), r) } ?? ""; Choices.ask(title, m, Choices.read(actions(), r)) { on.wrappedValue = false } }
}
extension Choices { static func say(_ v: AnyView, _ root: Root) -> String { let n = root.make(v, Seat(root: root, parent: nil, env: root.env)); func words(_ x: Node) -> String { (x as? TextNode).map { $0.t.runs.map(\.s).joined() } ?? x.kids.map(words).joined() }; let s = words(n); n.vanish(); return s } }
struct Held: ViewModifier { let items: () -> AnyView; func body(content: Content) -> some View { content.modifier(HeldInner(items: items)) } }
struct HeldInner: ViewModifier { let items: () -> AnyView; @State private var r: RootRef = RootRef(); func body(content: Content) -> some View { content.background(RootReader<EmptyView> { x in r.root = x; return EmptyView() }).onLongPressGesture(minimumDuration: 0.42) { if let x = r.root { Host.shared.ask("buzz", "medium"); let b = Choices.read(items(), x); if !b.isEmpty { Choices.ask("", "", b) {} } } } } }
final class RootRef { weak var root: Root? }
struct RootReader<V: View>: View, Primitive { typealias Body = Never; let f: (Root) -> V; init(_ f: @escaping (Root) -> V) { self.f = f }; func _node(_ c: Seat) -> Node { RootNode<V>(self, c) } }
@MainActor final class RootNode<V: View>: ClearNode { init(_ v: RootReader<V>, _ c: Seat) { super.init(c, RootReader<V>.self); child(0, v.f(root)) }; override func apply(_ v: Any) { child(0, (v as! RootReader<V>).f(root)) } }

/* ---------- small controls ---------- */

public struct Label<T: View, I: View>: View { let t: T, i: I; public init(@ViewBuilder title: () -> T, @ViewBuilder icon: () -> I) { t = title(); i = icon() }; public var body: some View { HStack(spacing: 6) { i; t } } }
public extension Label where T == Text, I == Image { init(_ k: LocalizedStringKey, systemImage: String) { t = Text(k); i = Image(systemName: systemImage) }; @_disfavoredOverload init<S: StringProtocol>(_ k: S, systemImage: String) { t = Text(k); i = Image(systemName: systemImage) } }
@MainActor @preconcurrency public protocol ToggleStyle { associatedtype Body: View; typealias Configuration = ToggleStyleConfiguration; @ViewBuilder func makeBody(configuration: Configuration) -> Body }
public struct ToggleStyleConfiguration { public struct Label: View { let v: AnyView; public var body: some View { v } }; public let label: Label; let b: Binding<Bool>; public var isOn: Bool { get { b.wrappedValue } nonmutating set { b.wrappedValue = newValue } } }
struct SwitchStyle: ToggleStyle { func makeBody(configuration c: Configuration) -> some View { _Switch(c: c) } }
struct _Switch: View { let c: ToggleStyleConfiguration; @Environment(\.tint) private var tint; @Environment(\.labelsHidden) private var bare
    var body: some View { let s = Button { withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) { c.isOn.toggle() } } label: { Rectangle().fill(c.isOn ? (tint ?? Color(0.52, 0.59, 0.42)) : Color(0.78, 0.72, 0.64)).frame(width: 50, height: 28).overlay(Rectangle().strokeBorder(Color(0.23, 0.16, 0.13), lineWidth: 3)).overlay(alignment: .leading) { Rectangle().fill(Color(1, 0.97, 0.91)).frame(width: 18, height: 18).offset(x: c.isOn ? 27 : 5) } }.buttonStyle(.plain)
        if bare { s } else { HStack { c.label; Spacer(); s } } } }
public struct Toggle<L: View>: View { let b: Binding<Bool>, l: L; @Environment(\.toggle) private var style; public init(isOn: Binding<Bool>, @ViewBuilder label: () -> L) { b = isOn; l = label() }; public var body: some View { let s = style ?? SwitchStyle(), c = ToggleStyleConfiguration(label: .init(v: AnyView(l)), b: b); func go<S: ToggleStyle>(_ s: S) -> AnyView { AnyView(s.makeBody(configuration: c)) }; return go(s) } }
public extension Toggle where L == Text { init(_ k: LocalizedStringKey, isOn: Binding<Bool>) { self.init(isOn: isOn) { Text(k) } }; @_disfavoredOverload init<S: StringProtocol>(_ k: S, isOn: Binding<Bool>) { self.init(isOn: isOn) { Text(k) } } }
public extension View { func toggleStyle<S: ToggleStyle>(_ s: S) -> some View { env { $0.toggle = s } } }

public struct Slider: View {
    let b: Binding<Double>, r: ClosedRange<Double>, step: Double, edit: (Bool) -> Void
    @Environment(\.tint) private var tint
    public init<V: BinaryFloatingPoint>(value v: Binding<V>, in r: ClosedRange<V> = 0...1, step: V? = nil, onEditingChanged: @escaping (Bool) -> Void = { _ in }) { b = Binding(get: { Double(v.wrappedValue) }, set: { v.wrappedValue = V($0) }); self.r = Double(r.lowerBound)...Double(r.upperBound); self.step = step.map { Double($0) } ?? 0; edit = onEditingChanged }
    public var body: some View {
        GeometryReader { g in let k = CGFloat((b.wrappedValue - r.lowerBound) / max(1e-9, r.upperBound - r.lowerBound))
            ZStack(alignment: .leading) { Rectangle().fill(Color(0.6, 0.52, 0.44)).frame(height: 6); Rectangle().fill(tint ?? .accentColor).frame(width: max(0, k * (g.size.width - 22)) + 11, height: 6); Rectangle().fill(Color(1, 0.97, 0.91)).frame(width: 22, height: 26).overlay(Rectangle().strokeBorder(Color(0.23, 0.16, 0.13), lineWidth: 3)).offset(x: k * (g.size.width - 22)) }
                .frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in edit(true); var x = r.lowerBound + Double(min(1, max(0, (v.location.x - 11) / max(1, g.size.width - 22)))) * (r.upperBound - r.lowerBound); if step > 0 { x = (x / step).rounded() * step }; b.wrappedValue = min(max(x, r.lowerBound), r.upperBound) }.onEnded { _ in edit(false) })
        }.frame(height: 32)
    }
}
public struct ProgressView: View { @Environment(\.tint) private var tint; let v: Double?; public init() { v = nil }; public init(value: Double?, total: Double = 1) { v = value.map { $0 / total } }; public init(_ t: LocalizedStringKey) { v = nil }
    private func dot(_ i: Int, _ n: Int) -> some View { let a: Double = i == n ? 1 : (i + 1) % 8 == n ? 0.7 : 0.3, t = CGFloat(i) * .pi / 4; return Rectangle().fill((tint ?? Color(0.5, 0.42, 0.36)).opacity(a)).frame(width: 4, height: 4).offset(x: 9 * cos(t), y: 9 * sin(t)) }
    public var body: some View { if let v { GeometryReader { g in ZStack(alignment: .leading) { Rectangle().fill(Color(0.6, 0.52, 0.44, 0.5)); Rectangle().fill(tint ?? .accentColor).frame(width: g.size.width * CGFloat(max(0, min(1, v)))) } }.frame(height: 6) } else { TimelineView(.animation(minimumInterval: 0.1)) { c in let n = Int(c.date.timeIntervalSinceReferenceDate * 8) % 8; ZStack { ForEach(0..<8) { i in dot(i, n) } }.frame(width: 24, height: 24) } } } }
public struct Link<L: View>: View { let u: URL, l: L; @Environment(\.openURL) private var open; public init(destination: URL, @ViewBuilder label: () -> L) { u = destination; l = label() }; public var body: some View { Button { open(u) } label: { l } } }
public extension Link where L == Text { init(_ k: LocalizedStringKey, destination: URL) { self.init(destination: destination) { Text(k) } } }
public struct ShareLink<L: View>: View { let s: String, l: L; var g: CGImage?; public init(picture: Image, label: L) { s = ""; g = picture.cg; l = label }; public init(item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> L) { s = [message?.runs.map(\.s).joined(), item.absoluteString].compactMap { $0 }.joined(separator: "\n"); l = label() }; public init(item: String, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> L) { s = item; l = label() }; public var body: some View { Button { if let g { Host.sharePicture?(g) } else { Host.shared.ask("share", s) } } label: { l } } }
public struct Menu<L: View, C: View>: View { let l: L, c: () -> C; @State private var r = RootRef(); public init(@ViewBuilder content: @escaping () -> C, @ViewBuilder label: () -> L) { c = content; l = label() }
    public var body: some View { Button { if let x = r.root { Choices.ask("", "", Choices.read(AnyView(c()), x)) {} } } label: { l }.background(RootReader<EmptyView> { x in r.root = x; return EmptyView() }) } }
public struct DatePickerComponents: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let date = DatePickerComponents(rawValue: 1), hourAndMinute = DatePickerComponents(rawValue: 2) }
public struct DatePicker<L: View>: View { let l: L, b: Binding<Date>, lo: Date?, hi: Date?, c: DatePickerComponents; @Environment(\.labelsHidden) private var bare
    init(l: L, b: Binding<Date>, lo: Date?, hi: Date?, c: DatePickerComponents) { self.l = l; self.b = b; self.lo = lo; self.hi = hi; self.c = c }
    public var body: some View {
        let f = DateFormatter(); f.dateStyle = c.contains(.date) ? .medium : .none; f.timeStyle = c.contains(.hourAndMinute) ? .short : .none
        let t = Button { DateAsks.ask(b, lo, hi, c) } label: { Text(f.string(from: b.wrappedValue)).padding(.horizontal, 12).padding(.vertical, 7).background(Color(0.9, 0.84, 0.74)).overlay(Rectangle().strokeBorder(Color(0.23, 0.16, 0.13), lineWidth: 2)) }.buttonStyle(.plain)
        return Group { if bare { t } else { HStack { l; Spacer(); t } } } } }
public extension DatePicker where L == Text {
    init(_ k: LocalizedStringKey, selection: Binding<Date>, displayedComponents: DatePickerComponents = [.date, .hourAndMinute]) { self.init(l: Text(k), b: selection, lo: nil, hi: nil, c: displayedComponents) }
    init(_ k: LocalizedStringKey, selection: Binding<Date>, in r: ClosedRange<Date>, displayedComponents: DatePickerComponents = [.date, .hourAndMinute]) { self.init(l: Text(k), b: selection, lo: r.lowerBound, hi: r.upperBound, c: displayedComponents) }
    init(_ k: LocalizedStringKey, selection: Binding<Date>, in r: PartialRangeThrough<Date>, displayedComponents: DatePickerComponents = [.date, .hourAndMinute]) { self.init(l: Text(k), b: selection, lo: nil, hi: r.upperBound, c: displayedComponents) }
    init(_ k: LocalizedStringKey, selection: Binding<Date>, in r: PartialRangeFrom<Date>, displayedComponents: DatePickerComponents = [.date, .hourAndMinute]) { self.init(l: Text(k), b: selection, lo: r.lowerBound, hi: nil, c: displayedComponents) }
}
@MainActor enum DateAsks { static var w: [Int: Binding<Date>] = [:], n = 1; static func ask(_ b: Binding<Date>, _ lo: Date?, _ hi: Date?, _ c: DatePickerComponents) { let id = n; n += 1; w[id] = b; Host.shared.ask("date", "\(id)|\(Int(b.wrappedValue.timeIntervalSince1970 * 1000))|\(lo.map { "\(Int($0.timeIntervalSince1970 * 1000))" } ?? "")|\(hi.map { "\(Int($0.timeIntervalSince1970 * 1000))" } ?? "")|\(c.rawValue)") }; static func got(_ id: Int, _ ms: Double) { w.removeValue(forKey: id)?.wrappedValue = Date(timeIntervalSince1970: ms / 1000) } }
public struct DatePickerStyleKind: Sendable { public static let graphical = DatePickerStyleKind(), compact = DatePickerStyleKind(), wheel = DatePickerStyleKind(), automatic = DatePickerStyleKind() }
public extension View { func datePickerStyle(_ s: DatePickerStyleKind) -> some View { self }; func pickerStyle(_ s: PickerStyleKind) -> some View { self }; func tabViewStyle(_ s: PageTabViewStyle) -> some View { self }; func progressViewStyle(_ s: CircularStyle) -> some View { self }; func listStyle(_ s: PlainListStyle) -> some View { self }; func menuStyle(_ s: PlainListStyle) -> some View { self }; func controlSize(_ s: ControlSize) -> some View { self }; func indexViewStyle(_ s: PlainListStyle) -> some View { self } }
public struct PickerStyleKind: Sendable { public static let segmented = PickerStyleKind(), menu = PickerStyleKind(), wheel = PickerStyleKind(), inline = PickerStyleKind() }
public struct PageTabViewStyle: Sendable { public enum IndexDisplayMode: Sendable { case automatic, always, never }; public static func page(indexDisplayMode: IndexDisplayMode = .automatic) -> PageTabViewStyle { PageTabViewStyle() }; public static let page = PageTabViewStyle() }
public struct CircularStyle: Sendable { public static let circular = CircularStyle() }
public struct PlainListStyle: Sendable { public static let plain = PlainListStyle() }
public enum ControlSize: Sendable { case mini, small, regular, large }
/// a row of choices
public struct Picker<L: View, V: Hashable, C: View>: View { let l: L, b: Binding<V>, c: C; @State private var r = RootRef(); init(l: L, b: Binding<V>, c: C) { self.l = l; self.b = b; self.c = c }
    public var body: some View { _PickRow(b: Binding(get: { AnyHashable(b.wrappedValue) }, set: { if let v = $0.base as? V { b.wrappedValue = v } }), c: AnyView(c)) } }
public extension Picker where L == Text { init(_ k: LocalizedStringKey, selection: Binding<V>, @ViewBuilder content: () -> C) { self.init(l: Text(k), b: selection, c: content()) }; @_disfavoredOverload init<S: StringProtocol>(_ k: S, selection: Binding<V>, @ViewBuilder content: () -> C) { self.init(l: Text(k), b: selection, c: content()) } }
struct _PickRow: View { let b: Binding<AnyHashable>, c: AnyView
    var body: some View { RootReader { r in let o = Choices.tagged(c, r); return HStack(spacing: 0) { ForEach(0..<o.count) { i in Button { b.wrappedValue = o[i].1 } label: { Text(o[i].0).lineLimit(1).minimumScaleFactor(0.7).padding(.vertical, 8).frame(maxWidth: .infinity).background(b.wrappedValue == o[i].1 ? Color(1, 0.97, 0.91) : Color(0.85, 0.78, 0.68)).overlay(Rectangle().strokeBorder(Color(0.23, 0.16, 0.13), lineWidth: 2)) }.buttonStyle(.plain) } } } } }
extension Choices { static func tagged(_ v: AnyView, _ root: Root) -> [(String, AnyHashable)] { let n = root.make(v, Seat(root: root, parent: nil, env: root.env)); var o: [(String, AnyHashable)] = []; func words(_ x: Node) -> String { (x as? TextNode).map { $0.t.runs.map(\.s).joined() } ?? x.kids.map(words).joined() }; func walk(_ x: Node) { if let t = x.traits.tag, x.kids.count == 1, !(x.kids[0].traits.tag != nil) || x is TextNode { o.append((words(x), t)); return }; if let t = x.traits.tag, x is TextNode { o.append((words(x), t)); return }; x.kids.forEach(walk) }; walk(n); n.vanish(); return o } }
/// pages you swipe between
public struct TabView<V: Hashable, C: View>: View { let sel: Binding<V>?, c: C; public init(selection: Binding<V>, @ViewBuilder content: () -> C) { sel = selection; c = content() }
    public var body: some View { RootReader { _ in _Pages(sel: sel.map { s in Binding(get: { AnyHashable(s.wrappedValue) }, set: { if let v = $0.base as? V { s.wrappedValue = v } }) }, c: c) } } }
struct _Pages<C: View>: View, Primitive { typealias Body = Never; let sel: Binding<AnyHashable>?, c: C; func _node(_ s: Seat) -> Node { PagesNode<C>(self, s) } }
@MainActor final class PagesNode<C: View>: ContainerNode, DragTarget {
    var v: _Pages<C>, x = Moving(0), now = 0, dx: CGFloat = 0
    init(_ v: _Pages<C>, _ c: Seat) { self.v = v; super.init(c, _Pages<C>.self); child(0, v.c) }
    override func apply(_ n: Any) { v = n as! _Pages<C>; child(0, v.c) }
    private var at: Int { v.sel.flatMap { s in parts.firstIndex { $0.trait(\.tag) == s.wrappedValue } } ?? now }
    override func measure(_ p: ProposedViewSize) -> CGSize { collect(); return p.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: parts.map { $0.size(p).height }.max() ?? 0)) }
    override func arrange(_ p: ProposedViewSize) { collect(); if at != now { x = Moving(from: x.value(root.now), to: Double(at), .easeOut(duration: 0.3), root.now); now = at }; let q = ProposedViewSize(frame.size); for (i, k) in parts.enumerated() { let s = k.size(q); k.place(CGRect(x: CGFloat(i) * frame.width + (frame.width - s.width) / 2, y: (frame.height - s.height) / 2, width: s.width, height: s.height), q) } }
    private var shift: CGFloat { CGFloat(x.value(root.now)) * frame.width - dx }
    override func draw(_ d: Pen) { if x.live(root.now) { root.moving = true }; d.save(); d.clip(bounds); d.push(-shift, 0); super.draw(d); d.pop(); d.pop() }
    override func hit(_ p: CGPoint, _ a: inout [Hit]) -> Bool { guard bounds.contains(p) else { return false }; _ = super.hit(CGPoint(x: p.x + shift, y: p.y), &a); a.append(Hit(node: self, kind: .drag(self, simultaneous: false))); return true }
    var least: CGFloat { 14 }
    func moved(_ g: DragGesture.Value) { dx = g.translation.width; root.poke() }
    func ended(_ g: DragGesture.Value, _ c: Bool) { let s = Double(shift / max(1, frame.width)); dx = 0; let t = c ? now : max(0, min(parts.count - 1, g.predictedEndTranslation.width < -frame.width / 3 ? now + 1 : g.predictedEndTranslation.width > frame.width / 3 ? now - 1 : now)); x = Moving(from: s, to: Double(t), .easeOut(duration: 0.28), Mem.now); now = t; if let k = parts[t].trait(\.tag) { v.sel?.wrappedValue = k }; root.poke() }
}
