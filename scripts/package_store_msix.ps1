param(
    [Parameter(Mandatory)][string]$IdentityName,
    [Parameter(Mandatory)][string]$Publisher,
    [Parameter(Mandatory)][string]$PublisherDisplayName,
    [string]$DisplayName = 'Oganesson TakeNotes',
    [switch]$NoPub
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$sdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
$makeAppx = Get-ChildItem "$sdkBin\*\x64\makeappx.exe" |
    Sort-Object { [version]$_.Directory.Parent.Name } -Descending |
    Select-Object -First 1
if (!$makeAppx) { throw 'Install the Windows SDK with MakeAppx.' }

$release = Join-Path $root 'build\windows\x64\runner\Release'
$versionLine = Select-String -Path "$root\pubspec.yaml" -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
if (!$versionLine) { throw 'Expected a Flutter version with a build number in pubspec.yaml.' }
$appVersion = $versionLine.Matches[0].Groups[1].Value
$buildNumber = $versionLine.Matches[0].Groups[2].Value
$version = "$appVersion.0"

Push-Location $root
try {
    $buildArgs = @('build', 'windows', '--release', '--dart-define=STORE_BUILD=true')
    if ($NoPub) { $buildArgs += '--no-pub' }
    flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows Store build failed.' }
} finally {
    Pop-Location
}
if ((Get-Item "$release\Oganesson.exe").VersionInfo.ProductVersion -ne "$appVersion+$buildNumber") {
    throw 'The Windows binary version does not match pubspec.yaml.'
}

$stage = Join-Path $env:TEMP ("oganesson-msix-" + [guid]::NewGuid())
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    Copy-Item "$release\*" $stage -Recurse
    $assets = New-Item -ItemType Directory -Path "$stage\StoreAssets"
    Add-Type -AssemblyName System.Drawing
    $icon = [Drawing.Image]::FromFile("$root\assets\icon\icon.png")
    try {
        foreach ($size in 44, 50, 150) {
            $logo = [Drawing.Bitmap]::new($icon, $size, $size)
            try {
                $logo.Save("$assets\Logo$size.png", [Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $logo.Dispose()
            }
        }
    } finally {
        $icon.Dispose()
    }

    $name = [Security.SecurityElement]::Escape($IdentityName)
    $subject = [Security.SecurityElement]::Escape($Publisher)
    $publisherLabel = [Security.SecurityElement]::Escape($PublisherDisplayName)
    $title = [Security.SecurityElement]::Escape($DisplayName)
    @"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
         xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
         xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
         IgnorableNamespaces="uap rescap">
  <Identity Name="$name" Publisher="$subject" Version="$version" ProcessorArchitecture="x64" />
  <Properties>
    <DisplayName>$title</DisplayName>
    <PublisherDisplayName>$publisherLabel</PublisherDisplayName>
    <Logo>StoreAssets\Logo50.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0" />
    <PackageDependency Name="Microsoft.VCLibs.140.00.UWPDesktop" Publisher="CN=Microsoft Corporation, O=Microsoft Corporation, L=Redmond, S=Washington, C=US" MinVersion="14.0.0.0" />
  </Dependencies>
  <Resources>
    <Resource Language="en-US" />
    <Resource Language="es-ES" />
  </Resources>
  <Applications>
    <Application Id="Oganesson" Executable="Oganesson.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="$title" Description="$title" BackgroundColor="transparent"
                          Square44x44Logo="StoreAssets\Logo44.png" Square150x150Logo="StoreAssets\Logo150.png" />
    </Application>
  </Applications>
  <Capabilities>
    <rescap:Capability Name="runFullTrust" />
  </Capabilities>
</Package>
"@ | Set-Content -LiteralPath "$stage\AppxManifest.xml" -Encoding utf8

    New-Item -ItemType Directory -Path $dist -Force | Out-Null
    $package = Join-Path $dist "Oganesson-$version-x64.msix"
    & $makeAppx.FullName pack /d $stage /p $package /o
    if ($LASTEXITCODE -ne 0) { throw 'MakeAppx could not create the Store package.' }
    Get-Item -LiteralPath $package
} finally {
    if ((Resolve-Path -LiteralPath $stage).Path -eq $stage) {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
