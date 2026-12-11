#!/usr/bin/env python3
"""Writes Grafit.xcodeproj/project.pbxproj from the folder layout. Run from the repository root:
    python3 scripts/generate_xcodeproj.py
(XcodeGen users can run `xcodegen` with project.yml instead.)"""
import hashlib, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def uid(*parts): return hashlib.md5("/".join(parts).encode()).hexdigest()[:24].upper()
def q(s): return s if s and all(c.isalnum() or c in "._/$" for c in s) else '"' + s.replace('"', '\\"') + '"'

objects = {}
def add(key, body): objects[key] = body

# --- file references and groups ------------------------------------------------
TOP = ["Grafit", "Shared", "GrafitWidgets"]
SKIP = {".DS_Store"}
file_types = {".swift": "sourcecode.swift", ".plist": "text.plist.xml", ".entitlements": "text.plist.entitlements",
              ".xcassets": "folder.assetcatalog", ".txt": "text", ".storyboard": "file.storyboard"}
refs = {}   # relative path -> file ref id

def walk(rel):
    gid = uid("group", rel)
    children = []
    full = os.path.join(ROOT, rel)
    for name in sorted(os.listdir(full)):
        if name in SKIP: continue
        crel = os.path.join(rel, name)
        ext = os.path.splitext(name)[1]
        if os.path.isdir(os.path.join(ROOT, crel)) and ext != ".xcassets":
            children.append(walk(crel))
        elif ext in file_types:
            fid = uid("file", crel); refs[crel] = fid
            add(fid, f"{{isa = PBXFileReference; lastKnownFileType = {file_types[ext]}; path = {q(name)}; sourceTree = \"<group>\"; }}")
            children.append(fid)
    add(gid, "{isa = PBXGroup; children = (" + "".join(c + ", " for c in children) + f"); path = {q(os.path.basename(rel))}; sourceTree = \"<group>\"; }}")
    return gid

top_groups = [walk(t) for t in TOP]
APP_PRODUCT, EXT_PRODUCT = uid("product", "app"), uid("product", "ext")
add(APP_PRODUCT, '{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Grafit.app; sourceTree = BUILT_PRODUCTS_DIR; }')
add(EXT_PRODUCT, '{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = GrafitWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR; }')
PRODUCTS = uid("group", "Products")
add(PRODUCTS, f'{{isa = PBXGroup; children = ({APP_PRODUCT}, {EXT_PRODUCT}, ); name = Products; sourceTree = "<group>"; }}')
MAIN = uid("group", "main")
add(MAIN, "{isa = PBXGroup; children = (" + "".join(g + ", " for g in top_groups) + PRODUCTS + ', ); sourceTree = "<group>"; }')

# --- build phases ---------------------------------------------------------------
def build_files(target, paths):
    ids = []
    for p in paths:
        bid = uid("build", target, p); ids.append(bid)
        add(bid, f"{{isa = PBXBuildFile; fileRef = {refs[p]}; }}")
    return ids

def phase(kind, target, files, extra=""):
    pid = uid("phase", kind, target)
    add(pid, f"{{isa = {kind}; buildActionMask = 2147483647; files = (" + "".join(f + ", " for f in files) + f"); {extra}runOnlyForDeploymentPostprocessing = 0; }}")
    return pid

swift = sorted(p for p in refs if p.endswith(".swift"))
app_sources = [p for p in swift if p.startswith(("Grafit/", "Shared/"))]
ext_sources = [p for p in swift if p.startswith(("GrafitWidgets/", "Shared/"))]
app_resources = sorted(p for p in refs if p.startswith("Grafit/") and p.endswith((".xcassets", ".txt", ".storyboard")))
ext_resources = sorted(p for p in refs if p.startswith("GrafitWidgets/") and p.endswith(".xcassets"))

embed_bf = uid("build", "embed", "ext")
add(embed_bf, f"{{isa = PBXBuildFile; fileRef = {EXT_PRODUCT}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }}")
app_phases = [phase("PBXSourcesBuildPhase", "app", build_files("app", app_sources)),
              phase("PBXFrameworksBuildPhase", "app", []),
              phase("PBXResourcesBuildPhase", "app", build_files("appres", app_resources)),
              phase("PBXCopyFilesBuildPhase", "app", [embed_bf], 'dstPath = ""; dstSubfolderSpec = 13; name = "Embed Foundation Extensions"; ')]
ext_phases = [phase("PBXSourcesBuildPhase", "ext", build_files("ext", ext_sources)),
              phase("PBXFrameworksBuildPhase", "ext", []),
              phase("PBXResourcesBuildPhase", "ext", build_files("extres", ext_resources))]

# --- configurations -------------------------------------------------------------
COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES", "GCC_C_LANGUAGE_STANDARD": "gnu11", "IPHONEOS_DEPLOYMENT_TARGET": "16.0",
    "SDKROOT": "iphoneos", "SWIFT_VERSION": "5.0", "MARKETING_VERSION": "4.0.0", "CURRENT_PROJECT_VERSION": "35",
    "DEVELOPMENT_TEAM": '""', "CODE_SIGN_STYLE": "Automatic", "TARGETED_DEVICE_FAMILY": '"1,2"',
}
DEBUG = {"DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES", "GCC_OPTIMIZATION_LEVEL": "0", "ONLY_ACTIVE_ARCH": "YES",
         "SWIFT_OPTIMIZATION_LEVEL": '"-Onone"', "SWIFT_ACTIVE_COMPILATION_CONDITIONS": '"DEBUG DEVELOPER_BETA"', "GCC_PREPROCESSOR_DEFINITIONS": '("DEBUG=1", "$(inherited)", )'}
RELEASE = {"DEBUG_INFORMATION_FORMAT": '"dwarf-with-dsym"', "SWIFT_COMPILATION_MODE": "wholemodule", "SWIFT_OPTIMIZATION_LEVEL": '"-O"',
           "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEVELOPER_BETA", "VALIDATE_PRODUCT": "YES"}
APP = {"PRODUCT_BUNDLE_IDENTIFIER": "hu.grafit", "PRODUCT_NAME": "Grafit", "INFOPLIST_FILE": "Grafit/Resources/Info.plist",
       "CODE_SIGN_ENTITLEMENTS": "Grafit/Resources/Grafit.entitlements", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
       "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor", "ENABLE_PREVIEWS": "YES",
       "LD_RUNPATH_SEARCH_PATHS": '("$(inherited)", "@executable_path/Frameworks", )'}
EXT = {"PRODUCT_BUNDLE_IDENTIFIER": "hu.grafit.widgets", "PRODUCT_NAME": "GrafitWidgets", "INFOPLIST_FILE": "GrafitWidgets/Info.plist",
       "CODE_SIGN_ENTITLEMENTS": "GrafitWidgets/GrafitWidgets.entitlements", "IPHONEOS_DEPLOYMENT_TARGET": "16.1", "SKIP_INSTALL": "YES",
       "APPLICATION_EXTENSION_API_ONLY": "YES",
       "LD_RUNPATH_SEARCH_PATHS": '("$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks", )'}

def config_list(owner, layers):
    ids = []
    for name, extra in (("Debug", DEBUG), ("Release", RELEASE)):
        cid = uid("config", owner, name); ids.append(cid)
        settings = {}
        for layer in layers(extra): settings.update(layer)
        body = "".join(f"{k} = {v}; " for k, v in sorted(settings.items()))
        add(cid, f"{{isa = XCBuildConfiguration; buildSettings = {{{body}}}; name = {name}; }}")
    lid = uid("configlist", owner)
    add(lid, "{isa = XCConfigurationList; buildConfigurations = (" + "".join(i + ", " for i in ids) + "); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }")
    return lid

project_configs = config_list("project", lambda extra: [COMMON, extra])
app_configs = config_list("app", lambda extra: [APP])
ext_configs = config_list("ext", lambda extra: [EXT])

# --- targets --------------------------------------------------------------------
APP_T, EXT_T, PROJECT = uid("target", "app"), uid("target", "ext"), uid("project")
proxy, dep = uid("proxy", "ext"), uid("dependency", "ext")
add(proxy, f'{{isa = PBXContainerItemProxy; containerPortal = {PROJECT}; proxyType = 1; remoteGlobalIDString = {EXT_T}; remoteInfo = GrafitWidgets; }}')
add(dep, f'{{isa = PBXTargetDependency; target = {EXT_T}; targetProxy = {proxy}; }}')
add(APP_T, "{isa = PBXNativeTarget; buildConfigurationList = " + app_configs + "; buildPhases = (" + "".join(p + ", " for p in app_phases)
    + f"); buildRules = (); dependencies = ({dep}, ); name = Grafit; productName = Grafit; productReference = {APP_PRODUCT}; productType = \"com.apple.product-type.application\"; }}")
add(EXT_T, "{isa = PBXNativeTarget; buildConfigurationList = " + ext_configs + "; buildPhases = (" + "".join(p + ", " for p in ext_phases)
    + f"); buildRules = (); dependencies = (); name = GrafitWidgets; productName = GrafitWidgets; productReference = {EXT_PRODUCT}; productType = \"com.apple.product-type.app-extension\"; }}")
add(PROJECT, "{isa = PBXProject; attributes = {BuildIndependentTargetsInParallel = 1; LastSwiftUpdateCheck = 1500; LastUpgradeCheck = 1500; "
    f"TargetAttributes = {{{APP_T} = {{CreatedOnToolsVersion = 15.0; }}; {EXT_T} = {{CreatedOnToolsVersion = 15.0; }}; }}; }}; "
    f"buildConfigurationList = {project_configs}; compatibilityVersion = \"Xcode 14.0\"; developmentRegion = hu; hasScannedForEncodings = 0; "
    f"knownRegions = (hu, en, Base, ); mainGroup = {MAIN}; productRefGroup = {PRODUCTS}; projectDirPath = \"\"; projectRoot = \"\"; "
    f"targets = ({APP_T}, {EXT_T}, ); }}")

out = "// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 56;\n\tobjects = {\n"
for k in sorted(objects): out += f"\t\t{k} = {objects[k]};\n"
out += f"\t}};\n\trootObject = {PROJECT};\n}}\n"
os.makedirs(os.path.join(ROOT, "Grafit.xcodeproj"), exist_ok=True)
open(os.path.join(ROOT, "Grafit.xcodeproj", "project.pbxproj"), "w").write(out)

# Shared scheme so Xcode (and xcodebuild) find "Grafit" without opening the UI first.
scheme_dir = os.path.join(ROOT, "Grafit.xcodeproj", "xcshareddata", "xcschemes"); os.makedirs(scheme_dir, exist_ok=True)
ref = lambda t, name, product: (f'<BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{t}" '
                                f'BuildableName = "{product}" BlueprintName = "{name}" ReferencedContainer = "container:Grafit.xcodeproj"></BuildableReference>')
open(os.path.join(scheme_dir, "Grafit.xcscheme"), "w").write(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1500" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            {ref(APP_T, "Grafit", "Grafit.app")}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES"></TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         {ref(APP_T, "Grafit", "Grafit.app")}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES"></ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug"></AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"></ArchiveAction>
</Scheme>
''')
print(f"Wrote Grafit.xcodeproj: {len(app_sources)} app sources, {len(ext_sources)} widget sources, {len(app_resources)} app resources")
