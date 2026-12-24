pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.services

FocusScope {
    id: root

    property bool degrees: true
    property string result: ""
    property bool approximate: false
    property string error: ""

    function calculate(): void {
        const input = expression.text.trim();
        if (!input || calculator.running)
            return;

        root.result = "";
        root.error = "";
        calculator.submittedText = input;
        calculator.submittedDegrees = root.degrees;
        calculator.command = ["qalc", "-defaults", "-m", "2000", "-s", "upxrates 0",
            "-s", root.degrees ? "angle degrees" : "angle radians", "--", input];
        calculator.running = true;
    }

    Process {
        id: calculator
        property string submittedText
        property bool submittedDegrees

        environment: ({ "LC_ALL": "C.UTF-8" })
        stdout: StdioCollector { id: output }
        onExited: exitCode => {
            if (expression.text.trim() !== submittedText || root.degrees !== submittedDegrees)
                return;

            // Non-terse output includes warnings about inputs qalc would otherwise silently fix.
            const lines = output.text.trim().split("\n");
            const diagnostic = lines.find(line => /^(error|warning): /i.test(line));
            const answer = lines[lines.length - 1];
            const separator = answer.match(/.* ([=≈]) (.+)$/);
            if (exitCode !== 0 || diagnostic || !separator) {
                root.error = diagnostic?.replace(/^[^:]+: /, "") ?? Translation.tr("Could not calculate this expression.");
                return;
            }
            root.approximate = separator[1] === "≈";
            root.result = separator[2];
        }
    }

    component CalculatorButton: RippleButton {
        id: button
        Layout.fillWidth: true
        implicitHeight: 42
        buttonRadius: Appearance.rounding.small
        colBackground: Appearance.colors.colLayer2
        colBackgroundHover: Appearance.colors.colLayer2Hover
        colBackgroundActive: Appearance.colors.colLayer2Active
        Accessible.name: button.text

        contentItem: StyledText {
            text: button.text
            color: button.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, card.implicitHeight + 24)
        ScrollBar.vertical: StyledScrollBar {}

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(560, viewport.width - 24)
            implicitHeight: controls.implicitHeight + 32
            height: implicitHeight
            color: Appearance.colors.colLayer1
            radius: Appearance.rounding.large

            ColumnLayout {
                id: controls
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Scientific calculator")
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.title
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: ["DEG", "RAD"]
                        delegate: CalculatorButton {
                            id: angleButton
                            required property string modelData
                            Layout.fillWidth: false
                            text: angleButton.modelData
                            toggled: root.degrees === (angleButton.modelData === "DEG")
                            Accessible.name: angleButton.modelData === "DEG" ? Translation.tr("Degrees") : Translation.tr("Radians")
                            Accessible.checkable: true
                            Accessible.checked: angleButton.toggled
                            onClicked: {
                                if (!angleButton.toggled) {
                                    root.degrees = angleButton.modelData === "DEG";
                                    root.result = "";
                                    root.error = "";
                                }
                                expression.forceActiveFocus();
                            }
                        }
                    }
                }

                ToolbarTextField {
                    id: expression
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    implicitHeight: 46
                    focus: true
                    colBackground: Appearance.colors.colLayer2
                    font.family: Appearance.font.family.monospace
                    selectByMouse: true
                    maximumLength: 1024
                    placeholderText: Translation.tr("e.g. sin(30) or 100 cm to m")
                    Accessible.name: Translation.tr("Expression")
                    onAccepted: root.calculate()
                    onTextChanged: {
                        root.result = "";
                        root.error = "";
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumHeight: 42
                        verticalAlignment: Text.AlignVCenter
                        text: root.error || (calculator.running ? Translation.tr("Calculating…")
                            : (root.approximate && root.result ? "≈ " : "") + root.result)
                        textFormat: Text.PlainText
                        color: root.error ? Appearance.colors.colError : Appearance.colors.colOnLayer1
                        font.pixelSize: root.error || calculator.running ? Appearance.font.pixelSize.normal : Appearance.font.pixelSize.title
                        font.family: Appearance.font.family.monospace
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    CalculatorButton {
                        Layout.fillWidth: false
                        text: Translation.tr("Copy")
                        enabled: root.result.length > 0
                        onClicked: Quickshell.clipboardText = root.result
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 5
                    uniformCellWidths: true

                    Repeater {
                        model: [
                            ["sin", "sin("], ["cos", "cos("], ["tan", "tan("], ["ln", "ln("], ["log₁₀", "log10("],
                            ["√", "sqrt("], ["^"], ["π", "pi"], ["("], [")"],
                            ["7"], ["8"], ["9"], ["÷", "/"], ["AC"],
                            ["4"], ["5"], ["6"], ["×", "*"], ["⌫"],
                            ["1"], ["2"], ["3"], ["−", "-"], ["!"],
                            ["0"], ["."], ["%"], ["+"], ["="]
                        ]

                        delegate: CalculatorButton {
                            id: key
                            required property var modelData
                            text: key.modelData[0]
                            toggled: key.text === "="
                            enabled: key.text !== "=" || (expression.text.trim().length > 0 && !calculator.running)
                            Accessible.name: {
                                switch (key.text) {
                                case "AC": return Translation.tr("Clear");
                                case "⌫": return Translation.tr("Backspace");
                                case "=": return Translation.tr("Calculate");
                                default: return key.text;
                                }
                            }

                            onClicked: {
                                expression.forceActiveFocus();
                                if (key.text === "=") {
                                    root.calculate();
                                } else if (key.text === "AC") {
                                    expression.clear();
                                } else if (expression.selectionStart !== expression.selectionEnd) {
                                    expression.remove(expression.selectionStart, expression.selectionEnd);
                                    if (key.text !== "⌫")
                                        expression.insert(expression.cursorPosition, key.modelData[1] ?? key.text);
                                } else if (key.text === "⌫") {
                                    expression.remove(Math.max(0, expression.cursorPosition - 1), expression.cursorPosition);
                                } else {
                                    expression.insert(expression.cursorPosition, key.modelData[1] ?? key.text);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
