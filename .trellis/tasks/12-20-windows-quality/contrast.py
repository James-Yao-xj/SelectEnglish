"""Run from the repository root. Static sRGB pairs with white as a reference field fill, no WPF rendering."""
from xml.etree import ElementTree as ET

app = ET.parse("Windows/App/App.xaml")
window = ET.parse("Windows/App/MainWindow.xaml")
brushes = {b.attrib["{http://schemas.microsoft.com/winfx/2006/xaml}Key"]: b.attrib["Color"]
           for b in app.findall(".//{*}SolidColorBrush")}


def luminance(value):
    if value.startswith("{StaticResource "):
        value = brushes[value[16:-1]]
    rgb = bytes.fromhex("FFFFFF" if value == "White" else value.removeprefix("#"))
    r, g, b = (v / 255 for v in rgb)
    def linear(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return .2126 * linear(r) + .7152 * linear(g) + .0722 * linear(b)


def setter(node, prop):
    return node.find(f"{{*}}Setter[@Property='{prop}']").attrib["Value"]


def check(name, color, surfaces, minimum):
    ratios = []
    for background in surfaces:
        low, high = sorted((luminance(color), luminance(background)))
        ratios.append((high + .05) / (low + .05))
    print(name, *[f"{x:.2f}" for x in ratios])
    if min(ratios) < minimum:
        failures.append(name)


failures = []
outer = window.getroot().attrib["Background"]
page = window.find(".//{*}TabControl").attrib["Background"]
button = app.find(".//{*}Style[@TargetType='Button']")
field = app.find(".//{*}Style[@TargetType='TextBox']")
check("Button", setter(button, "BorderBrush"), [outer, page, setter(button, "Background")], 3)
check("TextBox", setter(field, "BorderBrush"), [page, "White"], 3)
for tag in ("PasswordBox", "ListBox"):
    style = app.find(f".//{{*}}Style[@TargetType='{tag}']")
    check(tag, setter(style, "BorderBrush"), [page], 3)
check("Status", brushes["Accent"], [outer, page], 4.5)
triggers = window.find(".//{*}ControlTemplate.Triggers")
hover = setter(triggers.find("{*}Trigger[@Property='IsMouseOver']"), "Background")
selected = triggers.find("{*}Trigger[@Property='IsChecked']")
focus = triggers.find("{*}Trigger[@Property='IsKeyboardFocused']")
check("Section", brushes["Ink"], [page, hover], 4.5)
check("Selected", setter(selected, "Foreground"), [page, hover], 4.5)
dark = setter(focus, "Background")
check("Focus", setter(focus, "Foreground"), [dark], 4.5)
both = triggers.find("{*}MultiTrigger")
conditions = {(c.get("Property"), c.get("Value")) for c in both.findall(".//{*}Condition")}
if conditions != {("IsChecked", "True"), ("IsKeyboardFocused", "True")}:
    raise SystemExit("Unexpected focus underline trigger")
line = setter(both, "BorderBrush")
check("Focused selection underline", line, [dark, page], 3)
if failures:
    raise SystemExit("Below target: " + ", ".join(failures))
