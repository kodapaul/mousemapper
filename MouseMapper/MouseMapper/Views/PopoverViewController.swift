//
//  PopoverViewController.swift
//  MouseMapper
//
//  The interactive popover UI, built in pure AppKit (NSStackView + controls) to
//  keep memory low. Replaces the old NSMenu. The popover stays open during
//  "detect", so the user can press a button and watch the UI update live.
//
//  Pure presentation: reads state from AppViewModel, sends intent back to it.
//

import AppKit

final class PopoverViewController: NSViewController {

    private let viewModel: AppViewModel

    /// The popover hosting us — used to pin it open during detect so a mouse
    /// press doesn't dismiss it.
    weak var popover: NSPopover?

    // Local UI state for the detect flow
    private var isDetecting = false
    private var pendingButton: Int?
    private var actionPopup: NSPopUpButton?

    // Layout
    private let stack = NSStackView()
    private let contentWidth: CGFloat = 300

    init(viewModel: AppViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    // MARK: - View setup

    override func loadView() {
        let container = NSView()
        view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: contentWidth),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // Live update during detect: when a button is pressed, capture it.
        viewModel.onButtonPressed = { [weak self] number in
            self?.handleButtonPressed(number)
        }
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        refresh()
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        cancelDetect()   // reset detect state when the popover closes
    }

    // MARK: - Build the UI from current state

    private func refresh() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        addRow(makeTitle("MouseMapper"))

        if !viewModel.hasPermission {
            addRow(makeLabel("Accessibility permission needed.", secondary: true))
            addRow(makeRow([
                makeButton("Grant Access…", #selector(grantAccess)),
                makeButton("Re-check", #selector(recheck)),
            ]))
        } else {
            let enabled = makeCheckbox("Enabled", on: viewModel.config.isEnabled, action: #selector(toggleEnabled))
            enabled.isEnabled = !isDetecting
            addRow(enabled)

            addSeparator()
            addRow(makeLabel("Mappings", secondary: true))
            buildMappings()

            addSeparator()
            buildDetect()
        }

        addSeparator()
        addRow(makeButton("Quit MouseMapper", #selector(quitApp)))
    }

    private func buildMappings() {
        if viewModel.config.mappings.isEmpty {
            addRow(makeLabel("No mappings yet.", secondary: true))
            return
        }
        for mapping in viewModel.config.mappings {
            let label = makeLabel("\(self.label(for: mapping.input))  →  \(mapping.action.displayName)")
            let remove = MappingButton(title: "Remove", target: self, action: #selector(removeMapping(_:)))
            remove.bezelStyle = .rounded
            remove.translatesAutoresizingMaskIntoConstraints = false
            remove.mapping = mapping
            remove.isEnabled = !isDetecting
            addRow(makeRow([label, NSView.spacer(), remove]))
        }
    }

    private func buildDetect() {
        if !isDetecting {
            addRow(makeButton("Detect Button", #selector(startDetect)))
            return
        }

        // Detecting — everything else is grayed out (handled per-control above).
        if let number = pendingButton {
            addRow(makeLabel("Detected: button \(number)"))

            let popup = NSPopUpButton()
            popup.addItems(withTitles: MappingAction.allCases.map { $0.displayName })
            popup.translatesAutoresizingMaskIntoConstraints = false
            actionPopup = popup

            addRow(makeRow([
                popup,
                makeButton("Add", #selector(confirmAdd)),
                makeButton("Cancel", #selector(cancelDetectAction)),
            ]))
        } else {
            addRow(makeLabel("Press a mouse button…"))
            addRow(makeButton("Cancel", #selector(cancelDetectAction)))
        }
    }

    // MARK: - Detect flow

    private func handleButtonPressed(_ number: Int) {
        guard isDetecting else { return }
        pendingButton = number
        refresh()
    }

    private func setPinned(_ pinned: Bool) {
        // .applicationDefined = won't auto-close (so a mouse press during detect
        // doesn't dismiss it). .transient = closes when you click away.
        popover?.behavior = pinned ? .applicationDefined : .transient
    }

    private func cancelDetect() {
        isDetecting = false
        pendingButton = nil
        actionPopup = nil
        setPinned(false)
    }

    // MARK: - Actions

    @objc private func toggleEnabled() { viewModel.setEnabled(!viewModel.config.isEnabled) ; refresh() }
    @objc private func grantAccess() { viewModel.requestPermission() }
    @objc private func recheck() { viewModel.refreshPermission(); refresh() }
    @objc private func clearAll() { viewModel.clearMappings(); refresh() }
    @objc private func quitApp() { viewModel.quit() }

    @objc private func startDetect() {
        isDetecting = true
        pendingButton = nil
        setPinned(true)
        refresh()
    }

    @objc private func cancelDetectAction() {
        cancelDetect()
        refresh()
    }

    @objc private func confirmAdd() {
        guard let number = pendingButton, let popup = actionPopup else { return }
        let action = MappingAction.allCases[popup.indexOfSelectedItem]
        viewModel.addMapping(button: number, action: action)
        cancelDetect()
        refresh()
    }

    @objc private func removeMapping(_ sender: MappingButton) {
        guard let mapping = sender.mapping else { return }
        viewModel.removeMapping(mapping)
        refresh()
    }

    // MARK: - View builders

    private func addRow(_ v: NSView) {
        stack.addArrangedSubview(v)
        v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -28).isActive = true
    }

    private func addSeparator() {
        let box = NSBox()
        box.boxType = .separator
        box.translatesAutoresizingMaskIntoConstraints = false
        addRow(box)
    }

    private func makeTitle(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .boldSystemFont(ofSize: 13)
        return label
    }

    private func makeLabel(_ text: String, secondary: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        if secondary { label.textColor = .secondaryLabelColor }
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        return label
    }

    private func makeButton(_ title: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }

    private func makeCheckbox(_ title: String, on: Bool, action: Selector) -> NSButton {
        let button = NSButton(checkboxWithTitle: title, target: self, action: action)
        button.state = on ? .on : .off
        return button
    }

    private func makeRow(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.spacing = 8
        row.alignment = .centerY
        return row
    }

    private func label(for input: MouseInput) -> String {
        switch input {
        case .button(let n): "Button \(n)"
        case .scroll(let d): "Scroll \(d.rawValue)"
        }
    }
}

// MARK: - Helpers

/// An NSButton that carries the mapping it refers to (for the Remove action).
private final class MappingButton: NSButton {
    var mapping: Mapping?
}

private extension NSView {
    /// A flexible spacer that pushes following views to the trailing edge.
    static func spacer() -> NSView {
        let v = NSView()
        v.setContentHuggingPriority(.init(1), for: .horizontal)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }
}

/// Human-readable action names (presentation logic, kept out of the model).
extension MappingAction {
    var displayName: String {
        switch self {
        case .missionControl: "Mission Control"
        case .appExpose: "App Exposé"
        case .launchpad: "Launchpad"
        case .showDesktop: "Show Desktop"
        case .spaceLeft: "Move Space Left"
        case .spaceRight: "Move Space Right"
        }
    }
}
