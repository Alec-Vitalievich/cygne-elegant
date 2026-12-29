#!/usr/bin/env python3
"""Regenerate the dependency-free Xcode project without overwriting artwork."""
from pathlib import Path
import hashlib, json, math, plistlib, struct, wave


ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'PetalStretch'
RES = APP / 'Resources'
RES.mkdir(parents=True, exist_ok=True)

assets = APP / 'Assets.xcassets'

# Stable identifiers; explicit build phases make it compatible with Xcode 15+.
def uid(text): return hashlib.sha256(text.encode()).hexdigest()[:24].upper()
objects=[]
def obj(key,body): objects.append(f'\t\t{uid(key)} = {{ {body} }};'); return uid(key)
def quote(text): return json.dumps(str(text))
def refs(keys): return '(' + ', '.join(uid(k) for k in keys) + ',)'
sources=sorted(APP.rglob('*.swift'))
resources=[RES/'Ballet_48pt-Regular.ttf',RES/'OFL.txt',RES/'chime.wav',RES/'Voice',RES/'PrivacyInfo.xcprivacy',assets]
file_keys=[];source_keys=[];resource_keys=[]
for path in sources+resources+[APP/'Info.plist']:
    rel=path.relative_to(APP).as_posix(); key='file:'+rel; file_keys.append(key)
    ext=path.suffix
    # A folder reference: every clip inside is copied, so new ones need no project change.
    kind={'.swift':'sourcecode.swift','.ttf':'file', '.txt':'text','.wav':'audio.wav','.xcprivacy':'text.xml','.xcassets':'folder.assetcatalog','.plist':'text.plist.xml','':'folder'}[ext]
    obj(key,f'isa = PBXFileReference; lastKnownFileType = {kind}; path = {quote(rel)}; sourceTree = "<group>";')
    if path in sources+resources:
        build='build:'+rel; obj(build,f'isa = PBXBuildFile; fileRef = {uid(key)};')
        (source_keys if path in sources else resource_keys).append(build)
obj('appProduct','isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = PetalStretch.app; sourceTree = BUILT_PRODUCTS_DIR;')
obj('appGroup',f'isa = PBXGroup; children = {refs(file_keys)}; path = PetalStretch; sourceTree = "<group>";')
obj('products',f'isa = PBXGroup; children = {refs(["appProduct"])}; name = Products; sourceTree = "<group>";')
obj('rootGroup',f'isa = PBXGroup; children = {refs(["appGroup","products"])}; sourceTree = "<group>";')
obj('sources',f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {refs(source_keys)}; runOnlyForDeploymentPostprocessing = 0;')
obj('resources',f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = {refs(resource_keys)}; runOnlyForDeploymentPostprocessing = 0;')
obj('frameworks','isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
target_settings={
 'ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon', 'CODE_SIGN_STYLE':'Automatic',
 'CURRENT_PROJECT_VERSION':'18', 'DEVELOPMENT_TEAM':'', 'ENABLE_PREVIEWS':'YES',
 'GENERATE_INFOPLIST_FILE':'NO', 'INFOPLIST_FILE':'PetalStretch/Info.plist',
 'IPHONEOS_DEPLOYMENT_TARGET':'17.0', 'MARKETING_VERSION':'2.10.1',
 'PRODUCT_BUNDLE_IDENTIFIER':'com.personal.petalstretch', 'PRODUCT_NAME':'$(TARGET_NAME)',
 'SDKROOT':'iphoneos','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator',
 'SUPPORTS_MACCATALYST':'NO','SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD':'NO',
 'SWIFT_VERSION':'5.0','SWIFT_STRICT_CONCURRENCY':'minimal','TARGETED_DEVICE_FAMILY':'1,2',
}
for mode in ['Debug','Release']:
    settings=target_settings | {'SWIFT_OPTIMIZATION_LEVEL':'-Onone' if mode=='Debug' else '-O'}
    if mode=='Debug': settings |= {'SWIFT_ACTIVE_COMPILATION_CONDITIONS':'DEBUG'}
    obj('target'+mode,'isa = XCBuildConfiguration; buildSettings = { '+ ' '.join(k+' = '+quote(v)+';' for k,v in settings.items())+' }; name = '+mode+';')
    project_settings={'ALWAYS_SEARCH_USER_PATHS':'NO','CLANG_ENABLE_MODULES':'YES','CLANG_ENABLE_OBJC_ARC':'YES','DEBUG_INFORMATION_FORMAT':'dwarf' if mode=='Debug' else 'dwarf-with-dsym','ENABLE_USER_SCRIPT_SANDBOXING':'YES','IPHONEOS_DEPLOYMENT_TARGET':'17.0','SDKROOT':'iphoneos','SWIFT_VERSION':'5.0'}
    obj('project'+mode,'isa = XCBuildConfiguration; buildSettings = { '+ ' '.join(k+' = '+quote(v)+';' for k,v in project_settings.items())+' }; name = '+mode+';')
obj('targetConfig',f'isa = XCConfigurationList; buildConfigurations = {refs(["targetDebug","targetRelease"])}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
obj('projectConfig',f'isa = XCConfigurationList; buildConfigurations = {refs(["projectDebug","projectRelease"])}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
obj('target',f'isa = PBXNativeTarget; buildConfigurationList = {uid("targetConfig")}; buildPhases = {refs(["sources","frameworks","resources"])}; buildRules = (); dependencies = (); name = PetalStretch; productName = PetalStretch; productReference = {uid("appProduct")}; productType = "com.apple.product-type.application";')
obj('project',f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = YES; LastSwiftUpdateCheck = 1500; LastUpgradeCheck = 1500; TargetAttributes = {{ {uid("target")} = {{ CreatedOnToolsVersion = 15.0; ProvisioningStyle = Automatic; }}; }}; }}; buildConfigurationList = {uid("projectConfig")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base,); mainGroup = {uid("rootGroup")}; productRefGroup = {uid("products")}; projectDirPath = ""; projectRoot = ""; targets = {refs(["target"])};')
proj=ROOT/'PetalStretch.xcodeproj';proj.mkdir(exist_ok=True)
(proj/'project.pbxproj').write_text('// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n\tobjects = {\n'+'\n'.join(objects)+'\n\t};\n\trootObject = '+uid('project')+';\n}\n')
scheme=proj/'xcshareddata'/'xcschemes';scheme.mkdir(parents=True,exist_ok=True)
reference=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid("target")}" BuildableName="PetalStretch.app" BlueprintName="PetalStretch" ReferencedContainer="container:PetalStretch.xcodeproj"/>'
(scheme/'PetalStretch.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1500" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{reference}</BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables/></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{reference}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{reference}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>''')
workspace=proj/'project.xcworkspace';workspace.mkdir(exist_ok=True)
(workspace/'contents.xcworkspacedata').write_text('<?xml version="1.0" encoding="UTF-8"?><Workspace version="1.0"><FileRef location="self:"/></Workspace>')
print(f'Generated Xcode project: {len(sources)} Swift files, one app target.')
