#!/usr/bin/env python3
"""
Generates ShosFruits.xcodeproj/project.pbxproj.

Hand-writing a pbxproj drifts fast: one stale UUID and Xcode refuses to open the
project. This generator derives every identifier from the file path, so adding a
Swift file to the lists below is the whole workflow.

Run from the repo root:  python3 scripts/gen_project.py
"""
from __future__ import annotations

import hashlib
import pathlib
import textwrap

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECT = ROOT / "ShosFruits.xcodeproj"
BUNDLE = "com.shosfruits.app"

APP_SOURCES = [
    "ShosFruits/ShosFruitsApp.swift",
    "ShosFruits/Core/AppModel.swift",
    "ShosFruits/Core/Capabilities.swift",
    "ShosFruits/Core/DeviceInfo.swift",
    "ShosFruits/Core/DeviceSnapshot.swift",
    "ShosFruits/Core/Diagnostics.swift",
    "ShosFruits/Core/Storage.swift",
    "ShosFruits/Core/Theme.swift",
    "ShosFruits/Core/Plugin/PluginRegistry.swift",
    "ShosFruits/Features/HomeView.swift",
    "ShosFruits/Features/SettingsView.swift",
    "ShosFruits/Features/StudioView.swift",
    "ShosFruits/Features/SystemView.swift",
    "ShosFruits/Features/Diagnostics/DiagnosticsView.swift",
    "ShosFruits/Features/Files/BundleArchiver.swift",
    "ShosFruits/Features/Files/FileWorkshopView.swift",
    "ShosFruits/Features/Fonts/FontLabView.swift",
    "ShosFruits/Features/Icons/IconSheet.swift",
    "ShosFruits/Features/Icons/IconStudioView.swift",
    "ShosFruits/Features/Wallpapers/ImageExporter.swift",
    "ShosFruits/Features/Wallpapers/WallpaperDesign.swift",
    "ShosFruits/Features/Wallpapers/WallpaperRenderer.swift",
    "ShosFruits/Features/Wallpapers/WallpaperStudioView.swift",
    "ShosFruits/Features/Widgets/WidgetComposerView.swift",
]

WIDGET_SOURCES = ["ShosFruitsWidget/ShosFruitsWidget.swift"]

APP_RESOURCES = ["ShosFruits/Resources/Assets.xcassets"]

APP_OTHER = {
    "ShosFruits/Resources/Info.plist": ("plist", "text.plist.xml"),
    "ShosFruits/Resources/ShosFruits.entitlements": ("entitlements", "text.plist.entitlements"),
}
WIDGET_OTHER = {
    "ShosFruitsWidget/Info.plist": ("plist", "text.plist.xml"),
    "ShosFruitsWidget/ShosFruitsWidget.entitlements": (
        "entitlements", "text.plist.entitlements",
    ),
}
ROOT_OTHER = {
    "Config/ExportOptions.plist": ("plist", "text.plist.xml"),
    "README.md": ("net.daringfireball.markdown", "net.daringfireball.markdown"),
    "RESEARCH.md": ("net.daringfireball.markdown", "net.daringfireball.markdown"),
}

APP_TARGET = "ShosFruits"
WIDGET_TARGET = "ShosFruitsWidget"

# Set by --no-widget. A WidgetKit extension has its own bundle id
# (com.shosfruits.app.widget) and therefore needs its own provisioning profile.
# Anyone who registered only the app id cannot sign the extension, so the whole
# archive fails at codesign. Generating without the target solves that without
# touching the source.
INCLUDE_WIDGET = True


def _parse_argv(argv: list[str]) -> None:
    global INCLUDE_WIDGET
    for arg in argv:
        if arg == "--no-widget":
            INCLUDE_WIDGET = False
        elif arg in ("-h", "--help"):
            print(__doc__.strip())
            print("\nOptions:\n  --no-widget   omit the WidgetKit extension "
                  "(use when you only have an app-id provisioning profile)")
            raise SystemExit(0)
        else:
            raise SystemExit(f"unknown argument: {arg}")


def uid(*parts: str) -> str:
    """24-char uppercase hex, stable per path."""
    digest = hashlib.sha256("|".join(parts).encode()).hexdigest().upper()
    return digest[:24]


class Writer:
    def __init__(self) -> None:
        self.lines: list[str] = []
        self.refs: dict[str, str] = {}

    def add(self, line: str = "", indent: int = 0) -> None:
        self.lines.append("\t" * indent + line)

    def text(self) -> str:
        return "\n".join(self.lines) + "\n"


def file_type(path: str) -> tuple[str, str]:
    suffix = pathlib.Path(path).suffix.lower()
    if suffix == ".swift":
        return "sourcecode.swift", "sourcecode.swift"
    if suffix == ".xcassets":
        return "folder.assetcatalog", "folder.assetcatalog"
    if suffix == ".plist":
        return "plist", "text.plist.xml"
    if suffix == ".entitlements":
        return "entitlements", "text.plist.entitlements"
    return "text", "text"


def build_pbxproj() -> str:
    w = Writer()

    all_files = (
        APP_SOURCES
        + (WIDGET_SOURCES if INCLUDE_WIDGET else [])
        + APP_RESOURCES
        + list(APP_OTHER)
        + (list(WIDGET_OTHER) if INCLUDE_WIDGET else [])
        + list(ROOT_OTHER)
    )

    # --- identifiers -------------------------------------------------------
    fileref = {p: uid("fileref", p) for p in all_files}
    buildfile = {p: uid("buildfile", p) for p in all_files}

    app_product = uid("product", APP_TARGET)
    widget_product = uid("product", WIDGET_TARGET)

    groups = {
        "root": uid("group", "root"),
        "app": uid("group", "ShosFruits"),
        "core": uid("group", "ShosFruits/Core"),
        "plugin": uid("group", "ShosFruits/Core/Plugin"),
        "features": uid("group", "ShosFruits/Features"),
        "ws": uid("group", "Features/Wallpapers"),
        "ic": uid("group", "Features/Icons"),
        "fo": uid("group", "Features/Fonts"),
        "fi": uid("group", "Features/Files"),
        "dg": uid("group", "Features/Diagnostics"),
        "wg": uid("group", "Features/Widgets"),
        "appres": uid("group", "ShosFruits/Resources"),
        "corext": uid("group", "ShosFruitsWidget"),
        "config": uid("group", "Config"),
        "products": uid("group", "Products"),
    }

    targets = {
        "app": uid("target", APP_TARGET),
        "widget": uid("target", WIDGET_TARGET),
    }

    project = uid("project", BUNDLE)
    proxy = uid("proxy", WIDGET_TARGET)
    dependency = uid("dependency", WIDGET_TARGET)

    app_sources_phase = uid("phase", "app-sources")
    app_resources_phase = uid("phase", "app-resources")
    app_frameworks_phase = uid("phase", "app-frameworks")
    widget_sources_phase = uid("phase", "widget-sources")
    widget_resources_phase = uid("phase", "widget-resources")
    widget_frameworks_phase = uid("phase", "widget-frameworks")
    embed_phase = uid("phase", "embed-extension")

    project_config_list = uid("configlist", "project")
    app_config_list = uid("configlist", APP_TARGET)
    widget_config_list = uid("configlist", WIDGET_TARGET)

    cfg = {
        "project-debug": uid("cfg", "project-debug"),
        "project-release": uid("cfg", "project-release"),
        "app-debug": uid("cfg", "app-debug"),
        "app-release": uid("cfg", "app-release"),
        "widget-debug": uid("cfg", "widget-debug"),
        "widget-release": uid("cfg", "widget-release"),
    }

    # --- header ------------------------------------------------------------
    w.add("// !$*UTF8*$!")
    w.add("{")
    w.add("archiveVersion = 1;", 1)
    w.add("classes = {", 1)
    w.add("};", 1)
    w.add("objectVersion = 56;", 1)
    w.add("objects = {", 1)

    # --- PBXBuildFile ------------------------------------------------------
    w.add("")
    w.add("/* Begin PBXBuildFile section */", 2)
    for path in APP_SOURCES:
        w.add(f"{buildfile[path]} /* {pathlib.Path(path).name} in Sources */ = "
              f"{{isa = PBXBuildFile; fileRef = {fileref[path]} /* "
              f"{pathlib.Path(path).name} */; }};", 3)
    for path in (WIDGET_SOURCES if INCLUDE_WIDGET else []):
        w.add(f"{buildfile[path]} /* {pathlib.Path(path).name} in Sources */ = "
              f"{{isa = PBXBuildFile; fileRef = {fileref[path]} /* "
              f"{pathlib.Path(path).name} */; }};", 3)
    for path in APP_RESOURCES:
        w.add(f"{buildfile[path]} /* {pathlib.Path(path).name} in Resources */ = "
              f"{{isa = PBXBuildFile; fileRef = {fileref[path]} /* "
              f"{pathlib.Path(path).name} */; }};", 3)
    w.add("/* End PBXBuildFile section */", 2)

    # --- PBXContainerItemProxy (widget only) ------------------------------
    if INCLUDE_WIDGET:
        w.add("")
        w.add("/* Begin PBXContainerItemProxy section */", 2)
        w.add(f"{proxy} /* PBXContainerItemProxy */ = {{", 3)
        w.add("isa = PBXContainerItemProxy;", 4)
        w.add(f"containerPortal = {project} /* Project object */;", 4)
        w.add("proxyType = 1;", 4)
        w.add(f"remoteGlobalIDString = {targets['widget']};", 4)
        w.add(f"remoteInfo = {WIDGET_TARGET};", 4)
        w.add("};", 3)
        w.add("/* End PBXContainerItemProxy section */", 2)

    # --- PBXCopyFilesBuildPhase -------------------------------------------
    if INCLUDE_WIDGET:
        w.add("")
        w.add("/* Begin PBXCopyFilesBuildPhase section */", 2)
        w.add(f"{embed_phase} /* Embed Foundation Extensions */ = {{", 3)
        w.add("isa = PBXCopyFilesBuildPhase;", 4)
        w.add("buildActionMask = 2147483647;", 4)
        w.add(f"dstPath = \"\";", 4)
        w.add("dstSubfolderSpec = 13;", 4)
        w.add("files = (", 4)
        w.add(f"{uid('embedfile', WIDGET_TARGET)} /* {WIDGET_TARGET}.appex in "
              f"Embed Foundation Extensions */,", 5)
        w.add(");", 4)
        w.add("name = \"Embed Foundation Extensions\";", 4)
        w.add("runOnlyForDeploymentPostprocessing = 0;", 4)
        w.add("};", 3)
        w.add("/* End PBXCopyFilesBuildPhase section */", 2)

        # The embedded appex needs its own PBXBuildFile entry.
        w.add("")
        w.add("/* Begin PBXBuildFile (embed) */", 2)
        w.add(f"{uid('embedfile', WIDGET_TARGET)} /* {WIDGET_TARGET}.appex in "
              f"Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = "
              f"{widget_product} /* {WIDGET_TARGET}.appex */; settings = "
              f"{{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};", 3)
        w.add("/* End PBXBuildFile (embed) */", 2)

    # --- PBXFileReference --------------------------------------------------
    w.add("")
    w.add("/* Begin PBXFileReference section */", 2)
    for path in all_files:
        ftype, _ = file_type(path)
        name = pathlib.Path(path).name
        w.add(f"{fileref[path]} /* {name} */ = {{isa = PBXFileReference; "
              f"lastKnownFileType = {ftype}; path = {name}; sourceTree = \"<group>\"; }};", 3)
    w.add(f"{app_product} /* {APP_TARGET}.app */ = {{isa = PBXFileReference; "
          f"explicitFileType = wrapper.application; includeInIndex = 0; "
          f"path = {APP_TARGET}.app; sourceTree = BUILT_PRODUCTS_DIR; }};", 3)
    if INCLUDE_WIDGET:
        w.add(f"{widget_product} /* {WIDGET_TARGET}.appex */ = {{isa = PBXFileReference; "
              f"explicitFileType = \"wrapper.app-extension\"; includeInIndex = 0; "
              f"path = {WIDGET_TARGET}.appex; sourceTree = BUILT_PRODUCTS_DIR; }};", 3)
    w.add("/* End PBXFileReference section */", 2)

    # --- PBXFrameworksBuildPhase ------------------------------------------
    w.add("")
    w.add("/* Begin PBXFrameworksBuildPhase section */", 2)
    frameworks = [(app_frameworks_phase, APP_TARGET)]
    if INCLUDE_WIDGET:
        frameworks.append((widget_frameworks_phase, WIDGET_TARGET))
    for phase, label in frameworks:
        w.add(f"{phase} /* Frameworks */ = {{", 3)
        w.add("isa = PBXFrameworksBuildPhase;", 4)
        w.add("buildActionMask = 2147483647;", 4)
        w.add("files = (", 4)
        w.add(");", 4)
        w.add("runOnlyForDeploymentPostprocessing = 0;", 4)
        w.add("};", 3)
    w.add("/* End PBXFrameworksBuildPhase section */", 2)

    # --- PBXGroup ----------------------------------------------------------
    def group(gid: str, name: str, children: list[str], path: str | None = None,
              source_tree: str | None = "<group>") -> None:
        w.add(f"{gid} /* {name} */ = {{", 3)
        w.add("isa = PBXGroup;", 4)
        w.add("children = (", 4)
        for child in children:
            w.add(f"{child},", 5)
        w.add(");", 4)
        if path is not None:
            w.add(f'path = "{path}";', 4)
        # sourceTree defaults to <group> (project-relative). Omitting it left the
        # groups without a base, and Xcode resolved every nested path one level
        # short: actool was handed
        #   <repo>/ShosFruits/Resources/Assets.xcassets
        # instead of
        #   <repo>/ShosFruits/ShosFruits/Resources/Assets.xcassets
        #
        # The value MUST be quoted: this file is an OpenStep property list, where
        # unquoted <...> means binary data, and `sourceTree = <group>;` makes the
        # whole project unparseable ("The project is damaged and cannot be opened
        # due to a parse error").
        if source_tree is not None:
            w.add(f'sourceTree = "{source_tree}";', 4)
        w.add("};", 3)

    def file_child(path: str) -> str:
        return f"{fileref[path]} /* {pathlib.Path(path).name} */"

    def group_child(gid: str, name: str) -> str:
        return f"{gid} /* {name} */"

    w.add("")
    w.add("/* Begin PBXGroup section */", 2)

    root_children = [
        group_child(groups["app"], "ShosFruits"),
        group_child(groups["config"], "Config"),
        file_child("README.md"),
        file_child("RESEARCH.md"),
        group_child(groups["products"], "Products"),
    ]
    if INCLUDE_WIDGET:
        root_children.insert(1, group_child(groups["corext"], "ShosFruitsWidget"))

    group(groups["root"], "ShosFruits", root_children)

    group(groups["app"], "ShosFruits", [
        file_child("ShosFruits/ShosFruitsApp.swift"),
        group_child(groups["core"], "Core"),
        group_child(groups["features"], "Features"),
        group_child(groups["appres"], "Resources"),
    ], path="ShosFruits")

    group(groups["core"], "Core", [
        file_child("ShosFruits/Core/AppModel.swift"),
        file_child("ShosFruits/Core/Capabilities.swift"),
        file_child("ShosFruits/Core/DeviceInfo.swift"),
        file_child("ShosFruits/Core/DeviceSnapshot.swift"),
        file_child("ShosFruits/Core/Diagnostics.swift"),
        file_child("ShosFruits/Core/Storage.swift"),
        file_child("ShosFruits/Core/Theme.swift"),
        group_child(groups["plugin"], "Plugin"),
    ], path="Core")

    group(groups["plugin"], "Plugin", [
        file_child("ShosFruits/Core/Plugin/PluginRegistry.swift"),
    ], path="Plugin")

    group(groups["features"], "Features", [
        file_child("ShosFruits/Features/HomeView.swift"),
        file_child("ShosFruits/Features/SettingsView.swift"),
        file_child("ShosFruits/Features/StudioView.swift"),
        file_child("ShosFruits/Features/SystemView.swift"),
        group_child(groups["ws"], "Wallpapers"),
        group_child(groups["ic"], "Icons"),
        group_child(groups["fo"], "Fonts"),
        group_child(groups["fi"], "Files"),
        group_child(groups["dg"], "Diagnostics"),
        group_child(groups["wg"], "Widgets"),
    ], path="Features")

    group(groups["ws"], "Wallpapers", [
        file_child("ShosFruits/Features/Wallpapers/ImageExporter.swift"),
        file_child("ShosFruits/Features/Wallpapers/WallpaperDesign.swift"),
        file_child("ShosFruits/Features/Wallpapers/WallpaperRenderer.swift"),
        file_child("ShosFruits/Features/Wallpapers/WallpaperStudioView.swift"),
    ], path="Wallpapers")

    group(groups["ic"], "Icons", [
        file_child("ShosFruits/Features/Icons/IconSheet.swift"),
        file_child("ShosFruits/Features/Icons/IconStudioView.swift"),
    ], path="Icons")

    group(groups["fo"], "Fonts", [
        file_child("ShosFruits/Features/Fonts/FontLabView.swift"),
    ], path="Fonts")

    group(groups["fi"], "Files", [
        file_child("ShosFruits/Features/Files/BundleArchiver.swift"),
        file_child("ShosFruits/Features/Files/FileWorkshopView.swift"),
    ], path="Files")

    group(groups["dg"], "Diagnostics", [
        file_child("ShosFruits/Features/Diagnostics/DiagnosticsView.swift"),
    ], path="Diagnostics")

    group(groups["wg"], "Widgets", [
        file_child("ShosFruits/Features/Widgets/WidgetComposerView.swift"),
    ], path="Widgets")

    group(groups["appres"], "Resources", [
        file_child("ShosFruits/Resources/Assets.xcassets"),
        file_child("ShosFruits/Resources/Info.plist"),
        file_child("ShosFruits/Resources/ShosFruits.entitlements"),
    ], path="Resources")

    if INCLUDE_WIDGET:
        group(groups["corext"], "ShosFruitsWidget", [
            file_child("ShosFruitsWidget/ShosFruitsWidget.swift"),
            file_child("ShosFruitsWidget/Info.plist"),
            file_child("ShosFruitsWidget/ShosFruitsWidget.entitlements"),
        ], path="ShosFruitsWidget")

    group(groups["config"], "Config", [
        file_child("Config/ExportOptions.plist"),
    ], path="Config")

    product_children = [f"{app_product} /* {APP_TARGET}.app */"]
    if INCLUDE_WIDGET:
        product_children.append(f"{widget_product} /* {WIDGET_TARGET}.appex */")
    group(groups["products"], "Products", product_children,
          source_tree="BUILT_PRODUCTS_DIR")

    w.add("/* End PBXGroup section */", 2)

    # --- PBXNativeTarget ---------------------------------------------------
    w.add("")
    w.add("/* Begin PBXNativeTarget section */", 2)

    w.add(f"{targets['app']} /* {APP_TARGET} */ = {{", 3)
    w.add("isa = PBXNativeTarget;", 4)
    w.add(f"buildConfigurationList = {app_config_list} /* Build configuration list for "
          f"PBXNativeTarget \"{APP_TARGET}\" */;", 4)
    w.add("buildPhases = (", 4)
    w.add(f"{app_sources_phase} /* Sources */,", 5)
    w.add(f"{app_frameworks_phase} /* Frameworks */,", 5)
    w.add(f"{app_resources_phase} /* Resources */,", 5)
    if INCLUDE_WIDGET:
        w.add(f"{embed_phase} /* Embed Foundation Extensions */,", 5)
    w.add(");", 4)
    w.add("buildRules = (", 4)
    w.add(");", 4)
    w.add("dependencies = (", 4)
    if INCLUDE_WIDGET:
        w.add(f"{dependency} /* PBXTargetDependency */,", 5)
    w.add(");", 4)
    w.add(f"name = {APP_TARGET};", 4)
    w.add("productName = " + APP_TARGET + ";", 4)
    w.add(f"productReference = {app_product} /* {APP_TARGET}.app */;", 4)
    w.add("productType = \"com.apple.product-type.application\";", 4)
    w.add("};", 3)

    if INCLUDE_WIDGET:
        w.add(f"{targets['widget']} /* {WIDGET_TARGET} */ = {{", 3)
        w.add("isa = PBXNativeTarget;", 4)
        w.add(f"buildConfigurationList = {widget_config_list} /* Build configuration list for "
              f"PBXNativeTarget \"{WIDGET_TARGET}\" */;", 4)
        w.add("buildPhases = (", 4)
        w.add(f"{widget_sources_phase} /* Sources */,", 5)
        w.add(f"{widget_frameworks_phase} /* Frameworks */,", 5)
        w.add(f"{widget_resources_phase} /* Resources */,", 5)
        w.add(");", 4)
        w.add("buildRules = (", 4)
        w.add(");", 4)
        w.add("dependencies = (", 4)
        w.add(");", 4)
        w.add(f"name = {WIDGET_TARGET};", 4)
        w.add(f"productName = {WIDGET_TARGET};", 4)
        w.add(f"productReference = {widget_product} /* {WIDGET_TARGET}.appex */;", 4)
        w.add("productType = \"com.apple.product-type.app-extension\";", 4)
        w.add("};", 3)
    w.add("/* End PBXNativeTarget section */", 2)

    # --- PBXProject --------------------------------------------------------
    w.add("")
    w.add("/* Begin PBXProject section */", 2)
    w.add(f"{project} /* Project object */ = {{", 3)
    w.add("isa = PBXProject;", 4)
    w.add("attributes = {", 4)
    w.add("BuildIndependentTargetsInParallel = 1;", 5)
    w.add("LastSwiftUpdateCheck = 1500;", 5)
    w.add("LastUpgradeCheck = 1500;", 5)
    w.add("TargetAttributes = {", 5)
    w.add(f"{targets['app']} = {{", 6)
    w.add("CreatedOnToolsVersion = 15.0;", 7)
    w.add("};", 6)
    w.add(f"{targets['widget']} = {{", 6)
    w.add("CreatedOnToolsVersion = 15.0;", 7)
    w.add("};", 6)
    w.add("};", 5)
    w.add("};", 4)
    w.add(f"buildConfigurationList = {project_config_list} /* Build configuration list for "
          f"PBXProject \"ShosFruits\" */;", 4)
    w.add("compatibilityVersion = \"Xcode 14.0\";", 4)
    w.add("developmentRegion = en;", 4)
    w.add("hasScannedForEncodings = 0;", 4)
    w.add("knownRegions = (", 4)
    w.add("en,", 5)
    w.add("Base,", 5)
    w.add(");", 4)
    w.add(f"mainGroup = {groups['root']};", 4)
    w.add(f"productRefGroup = {groups['products']} /* Products */;", 4)
    w.add("projectDirPath = \"\";", 4)
    w.add("projectRoot = \"\";", 4)
    w.add("targets = (", 4)
    w.add(f"{targets['app']} /* {APP_TARGET} */,", 5)
    if INCLUDE_WIDGET:
        w.add(f"{targets['widget']} /* {WIDGET_TARGET} */,", 5)
    w.add(");", 4)
    w.add("};", 3)
    w.add("/* End PBXProject section */", 2)

    # --- PBXResourcesBuildPhase -------------------------------------------
    w.add("")
    w.add("/* Begin PBXResourcesBuildPhase section */", 2)
    w.add(f"{app_resources_phase} /* Resources */ = {{", 3)
    w.add("isa = PBXResourcesBuildPhase;", 4)
    w.add("buildActionMask = 2147483647;", 4)
    w.add("files = (", 4)
    for path in APP_RESOURCES:
        w.add(f"{buildfile[path]} /* {pathlib.Path(path).name} in Resources */,", 5)
    w.add(");", 4)
    w.add("runOnlyForDeploymentPostprocessing = 0;", 4)
    w.add("};", 3)

    w.add(f"{widget_resources_phase} /* Resources */ = {{", 3)
    w.add("isa = PBXResourcesBuildPhase;", 4)
    w.add("buildActionMask = 2147483647;", 4)
    w.add("files = (", 4)
    w.add(");", 4)
    w.add("runOnlyForDeploymentPostprocessing = 0;", 4)
    w.add("};", 3)
    w.add("/* End PBXResourcesBuildPhase section */", 2)

    # --- PBXSourcesBuildPhase ---------------------------------------------
    w.add("")
    w.add("/* Begin PBXSourcesBuildPhase section */", 2)
    source_phases = [(app_sources_phase, APP_SOURCES)]
    if INCLUDE_WIDGET:
        source_phases.append((widget_sources_phase, WIDGET_SOURCES))
    for phase, sources in source_phases:
        w.add(f"{phase} /* Sources */ = {{", 3)
        w.add("isa = PBXSourcesBuildPhase;", 4)
        w.add("buildActionMask = 2147483647;", 4)
        w.add("files = (", 4)
        for path in sources:
            w.add(f"{buildfile[path]} /* {pathlib.Path(path).name} in Sources */,", 5)
        w.add(");", 4)
        w.add("runOnlyForDeploymentPostprocessing = 0;", 4)
        w.add("};", 3)
    w.add("/* End PBXSourcesBuildPhase section */", 2)

    # --- PBXTargetDependency (widget only) --------------------------------
    if INCLUDE_WIDGET:
        w.add("")
        w.add("/* Begin PBXTargetDependency section */", 2)
        w.add(f"{dependency} /* PBXTargetDependency */ = {{", 3)
        w.add("isa = PBXTargetDependency;", 4)
        w.add(f"target = {targets['widget']} /* {WIDGET_TARGET} */;", 4)
        w.add(f"targetProxy = {proxy} /* PBXContainerItemProxy */;", 4)
        w.add("};", 3)
        w.add("/* End PBXTargetDependency section */", 2)

    # --- XCBuildConfiguration ---------------------------------------------
    project_common = textwrap.dedent("""\
        ALWAYS_SEARCH_USER_PATHS = NO;
        CLANG_ANALYZER_NONNULL = YES;
        CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION = YES_AGGRESSIVE;
        CLANG_CXX_LANGUAGE_STANDARD = "gnu++20";
        CLANG_ENABLE_MODULES = YES;
        CLANG_ENABLE_OBJC_ARC = YES;
        CLANG_ENABLE_OBJC_WEAK = YES;
        CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING = YES;
        CLANG_WARN_BOOL_CONVERSION = YES;
        CLANG_WARN_COMMA = YES;
        CLANG_WARN_CONSTANT_CONVERSION = YES;
        CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS = YES;
        CLANG_WARN_DIRECT_OBJC_ISA_USAGE = YES_ERROR;
        CLANG_WARN_DOCUMENTATION_COMMENTS = YES;
        CLANG_WARN_EMPTY_BODY = YES;
        CLANG_WARN_ENUM_CONVERSION = YES;
        CLANG_WARN_INFINITE_RECURSION = YES;
        CLANG_WARN_INT_CONVERSION = YES;
        CLANG_WARN_NON_LITERAL_NULL_CONVERSION = YES;
        CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF = YES;
        CLANG_WARN_OBJC_LITERAL_CONVERSION = YES;
        CLANG_WARN_OBJC_ROOT_CLASS = YES_ERROR;
        CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER = YES;
        CLANG_WARN_RANGE_LOOP_ANALYSIS = YES;
        CLANG_WARN_STRICT_PROTOTYPES = YES;
        CLANG_WARN_SUSPICIOUS_MOVE = YES;
        CLANG_WARN_UNGUARDED_AVAILABILITY = YES_AGGRESSIVE;
        CLANG_WARN_UNREACHABLE_CODE = YES;
        CLANG_WARN__DUPLICATE_METHOD_MATCH = YES;
        COPY_PHASE_STRIP = NO;
        DEBUG_INFORMATION_FORMAT = dwarf;
        ENABLE_STRICT_OBJC_MSGSEND = YES;
        ENABLE_TESTABILITY = YES;
        ENABLE_USER_SCRIPT_SANDBOXING = YES;
        GCC_C_LANGUAGE_STANDARD = gnu17;
        GCC_NO_COMMON_BLOCKS = YES;
        GCC_WARN_64_TO_32_BIT_CONVERSION = YES;
        GCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;
        GCC_WARN_UNDECLARED_SELECTOR = YES;
        GCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;
        GCC_WARN_UNUSED_FUNCTION = YES;
        GCC_WARN_UNUSED_VARIABLE = YES;
        IPHONEOS_DEPLOYMENT_TARGET = 17.0;
        LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
        MTL_FAST_MATH = YES;
        SDKROOT = iphoneos;
        SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
        SWIFT_OPTIMIZATION_LEVEL = "-Onone";
        """)

    project_release = textwrap.dedent("""\
        ALWAYS_SEARCH_USER_PATHS = NO;
        CLANG_ANALYZER_NONNULL = YES;
        CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION = YES_AGGRESSIVE;
        CLANG_CXX_LANGUAGE_STANDARD = "gnu++20";
        CLANG_ENABLE_MODULES = YES;
        CLANG_ENABLE_OBJC_ARC = YES;
        CLANG_ENABLE_OBJC_WEAK = YES;
        CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING = YES;
        CLANG_WARN_BOOL_CONVERSION = YES;
        CLANG_WARN_COMMA = YES;
        CLANG_WARN_CONSTANT_CONVERSION = YES;
        CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS = YES;
        CLANG_WARN_DIRECT_OBJC_ISA_USAGE = YES_ERROR;
        CLANG_WARN_DOCUMENTATION_COMMENTS = YES;
        CLANG_WARN_EMPTY_BODY = YES;
        CLANG_WARN_ENUM_CONVERSION = YES;
        CLANG_WARN_INFINITE_RECURSION = YES;
        CLANG_WARN_INT_CONVERSION = YES;
        CLANG_WARN_NON_LITERAL_NULL_CONVERSION = YES;
        CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF = YES;
        CLANG_WARN_OBJC_LITERAL_CONVERSION = YES;
        CLANG_WARN_OBJC_ROOT_CLASS = YES_ERROR;
        CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER = YES;
        CLANG_WARN_RANGE_LOOP_ANALYSIS = YES;
        CLANG_WARN_STRICT_PROTOTYPES = YES;
        CLANG_WARN_SUSPICIOUS_MOVE = YES;
        CLANG_WARN_UNGUARDED_AVAILABILITY = YES_AGGRESSIVE;
        CLANG_WARN_UNREACHABLE_CODE = YES;
        CLANG_WARN__DUPLICATE_METHOD_MATCH = YES;
        COPY_PHASE_STRIP = NO;
        DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
        ENABLE_NS_ASSERTIONS = NO;
        ENABLE_STRICT_OBJC_MSGSEND = YES;
        ENABLE_USER_SCRIPT_SANDBOXING = YES;
        GCC_C_LANGUAGE_STANDARD = gnu17;
        GCC_NO_COMMON_BLOCKS = YES;
        GCC_WARN_64_TO_32_BIT_CONVERSION = YES;
        GCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;
        GCC_WARN_UNDECLARED_SELECTOR = YES;
        GCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;
        GCC_WARN_UNUSED_FUNCTION = YES;
        GCC_WARN_UNUSED_VARIABLE = YES;
        IPHONEOS_DEPLOYMENT_TARGET = 17.0;
        LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
        MTL_FAST_MATH = YES;
        SDKROOT = iphoneos;
        SWIFT_COMPILATION_MODE = wholemodule;
        VALIDATE_PRODUCT = YES;
        """)

    app_common = textwrap.dedent(f"""\
        ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
        ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
        CODE_SIGN_ENTITLEMENTS = ShosFruits/Resources/ShosFruits.entitlements;
        CODE_SIGN_STYLE = Automatic;
        CURRENT_PROJECT_VERSION = 2;
        ENABLE_PREVIEWS = YES;
        GENERATE_INFOPLIST_FILE = NO;
        INFOPLIST_FILE = ShosFruits/Resources/Info.plist;
        IPHONEOS_DEPLOYMENT_TARGET = 17.0;
        LD_RUNPATH_SEARCH_PATHS = (
            "$(inherited)",
            "@executable_path/Frameworks",
        );
        MARKETING_VERSION = 2.0;
        PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE};
        PRODUCT_NAME = "$(TARGET_NAME)";
        SWIFT_EMIT_LOC_STRINGS = YES;
        SWIFT_VERSION = 5.0;
        TARGETED_DEVICE_FAMILY = "1,2";
        """)

    widget_common = textwrap.dedent(f"""\
        CODE_SIGN_ENTITLEMENTS = ShosFruitsWidget/ShosFruitsWidget.entitlements;
        CODE_SIGN_STYLE = Automatic;
        CURRENT_PROJECT_VERSION = 2;
        GENERATE_INFOPLIST_FILE = NO;
        INFOPLIST_FILE = ShosFruitsWidget/Info.plist;
        IPHONEOS_DEPLOYMENT_TARGET = 17.0;
        LD_RUNPATH_SEARCH_PATHS = (
            "$(inherited)",
            "@executable_path/Frameworks",
            "@executable_path/../../Frameworks",
        );
        MARKETING_VERSION = 2.0;
        PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE}.widget;
        PRODUCT_NAME = "$(TARGET_NAME)";
        SKIP_INSTALL = YES;
        SWIFT_EMIT_LOC_STRINGS = YES;
        SWIFT_VERSION = 5.0;
        TARGETED_DEVICE_FAMILY = "1,2";
        """)

    def emit_config(cid: str, name: str, settings: str) -> None:
        w.add(f"{cid} /* {name} */ = {{", 3)
        w.add("isa = XCBuildConfiguration;", 4)
        w.add("buildSettings = {", 4)
        for line in settings.strip().splitlines():
            w.add(line, 5)
        w.add("};", 4)
        w.add(f"name = {name};", 4)
        w.add("};", 3)

    w.add("")
    w.add("/* Begin XCBuildConfiguration section */", 2)
    emit_config(cfg["project-debug"], "Debug", project_common)
    emit_config(cfg["project-release"], "Release", project_release)
    emit_config(cfg["app-debug"], "Debug", app_common)
    emit_config(cfg["app-release"], "Release", app_common)
    if INCLUDE_WIDGET:
        emit_config(cfg["widget-debug"], "Debug", widget_common)
        emit_config(cfg["widget-release"], "Release", widget_common)
    w.add("/* End XCBuildConfiguration section */", 2)

    # --- XCConfigurationList ----------------------------------------------
    w.add("")
    w.add("/* Begin XCConfigurationList section */", 2)

    def emit_config_list(lid: str, label: str, debug: str, release: str) -> None:
        w.add(f"{lid} /* Build configuration list for {label} */ = {{", 3)
        w.add("isa = XCConfigurationList;", 4)
        w.add("buildConfigurations = (", 4)
        w.add(f"{debug} /* Debug */,", 5)
        w.add(f"{release} /* Release */,", 5)
        w.add(");", 4)
        w.add("defaultConfigurationIsVisible = 0;", 4)
        w.add("defaultConfigurationName = Release;", 4)
        w.add("};", 3)

    emit_config_list(project_config_list, 'PBXProject "ShosFruits"',
                     cfg["project-debug"], cfg["project-release"])
    emit_config_list(app_config_list, f'PBXNativeTarget "{APP_TARGET}"',
                     cfg["app-debug"], cfg["app-release"])
    if INCLUDE_WIDGET:
        emit_config_list(widget_config_list, f'PBXNativeTarget "{WIDGET_TARGET}"',
                         cfg["widget-debug"], cfg["widget-release"])
    w.add("/* End XCConfigurationList section */", 2)

    w.add("};", 1)
    w.add(f"rootObject = {project} /* Project object */;", 1)
    w.add("}")
    return w.text()


def write_assets() -> None:
    """Create the asset catalogue skeletons, but never clobber a finished one.

    The icon manifest is normally written by scripts/gen_icon.py, which knows the
    real PNG filename. Regenerating it here without that filename made actool
    fail with "None of the input catalogs contained a matching ... app icon set
    named AppIcon" on CI, so existing manifests are left alone.
    """
    base = ROOT / "ShosFruits/Resources/Assets.xcassets"
    (base / "AppIcon.appiconset").mkdir(parents=True, exist_ok=True)

    catalogue = base / "Contents.json"
    if not catalogue.exists():
        catalogue.write_text(
            '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'
        )

    icon_manifest = base / "AppIcon.appiconset/Contents.json"
    if not icon_manifest.exists():
        # Placeholder that points at the file gen_icon.py will produce.
        icon_manifest.write_text(
            textwrap.dedent("""\
            {
              "images" : [
                {
                  "filename" : "AppIcon-1024.png",
                  "idiom" : "universal",
                  "platform" : "ios",
                  "size" : "1024x1024"
                }
              ],
              "info" : {
                "author" : "xcode",
                "version" : 1
              }
            }
            """)
        )

    coloursets = {
        "AccentColor": 0xB6F09C,
        "LaunchBackground": 0x0B0E12,
        "WidgetBackground": 0x0C1014,
    }
    for name, hex_value in coloursets.items():
        folder = base / f"{name}.colorset"
        folder.mkdir(parents=True, exist_ok=True)
        manifest = folder / "Contents.json"
        if manifest.exists():
            continue
        r = ((hex_value >> 16) & 0xFF) / 255
        g = ((hex_value >> 8) & 0xFF) / 255
        b = (hex_value & 0xFF) / 255
        manifest.write_text(
            "{\n"
            '  "colors" : [\n'
            "    {\n"
            '      "color" : {\n'
            '        "color-space" : "srgb",\n'
            '        "components" : {\n'
            '          "alpha" : "1.000",\n'
            f'          "blue" : "{b:.3f}",\n'
            f'          "green" : "{g:.3f}",\n'
            f'          "red" : "{r:.3f}"\n'
            "        }\n"
            "      },\n"
            '      "idiom" : "universal"\n'
            "    }\n"
            "  ],\n"
            '  "info" : {\n'
            '    "author" : "xcode",\n'
            '    "version" : 1\n'
            "  }\n"
            "}\n"
        )


def main() -> None:
    write_assets()
    PROJECT.mkdir(exist_ok=True)
    (PROJECT / "project.pbxproj").write_text(build_pbxproj())

    # Shared scheme so `xcodebuild -scheme ShosFruits` works without opening Xcode.
    schemes = PROJECT / "xcshareddata/xcschemes"
    schemes.mkdir(parents=True, exist_ok=True)
    (schemes / "ShosFruits.xcscheme").write_text(
        textwrap.dedent(f"""\
        <?xml version="1.0" encoding="UTF-8"?>
        <Scheme LastUpgradeVersion = "1500" version = "1.7">
           <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
              <BuildActionEntries>
                 <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES"
                    buildForProfiling = "YES" buildForArchiving = "YES"
                    buildForAnalyzing = "YES">
                    <BuildableReference
                       BuildableIdentifier = "primary"
                       BlueprintIdentifier = "{uid('target', APP_TARGET)}"
                       BuildableName = "{APP_TARGET}.app"
                       BlueprintName = "{APP_TARGET}"
                       ReferencedContainer = "container:ShosFruits.xcodeproj">
                    </BuildableReference>
                 </BuildActionEntry>
              </BuildActionEntries>
           </BuildAction>
           <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
              <BuildableProductRunnable runnableDebuggingMode = "0">
                 <BuildableReference
                    BuildableIdentifier = "primary"
                    BlueprintIdentifier = "{uid('target', APP_TARGET)}"
                    BuildableName = "{APP_TARGET}.app"
                    BlueprintName = "{APP_TARGET}"
                    ReferencedContainer = "container:ShosFruits.xcodeproj">
                 </BuildableReference>
              </BuildableProductRunnable>
           </LaunchAction>
           <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
              <BuildableProductRunnable runnableDebuggingMode = "0">
                 <BuildableReference
                    BuildableIdentifier = "primary"
                    BlueprintIdentifier = "{uid('target', APP_TARGET)}"
                    BuildableName = "{APP_TARGET}.app"
                    BlueprintName = "{APP_TARGET}"
                    ReferencedContainer = "container:ShosFruits.xcodeproj">
                 </BuildableReference>
              </BuildableProductRunnable>
           </ProfileAction>
           <AnalyzeAction buildConfiguration = "Debug"/>
           <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"/>
        </Scheme>
        """)
    )

    print("wrote", PROJECT / "project.pbxproj")
    print("sources:", len(APP_SOURCES), "app +",
          len(WIDGET_SOURCES) if INCLUDE_WIDGET else 0, "widget")
    if not INCLUDE_WIDGET:
        print("widget extension omitted (--no-widget): "
              "no com.shosfruits.app.widget provisioning profile")


if __name__ == "__main__":
    import sys
    _parse_argv(sys.argv[1:])
    main()
