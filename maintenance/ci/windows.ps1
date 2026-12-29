param(
    [Parameter(Mandatory)][ValidateSet('x64', 'arm64')][string]$Architecture,
    [Parameter(Mandatory)][ValidateSet('lua55', 'luajit')][string]$Runtime,
    [Parameter(Mandatory)][string]$WorkDirectory,
    [ValidateSet('20', '23')][string]$CppStandard = '20'
)

$ErrorActionPreference = 'Stop'

function Invoke-SolNativeCommand {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed with exit code $LASTEXITCODE"
    }
}

function Get-SolVerifiedFile {
    param([string]$Url, [string]$Destination, [string]$Sha256)
    Invoke-SolNativeCommand curl.exe @('--fail', '--location', '--silent', '--show-error',
        '--retry', '3', '--output', $Destination, $Url)
    if ((Get-FileHash -Algorithm SHA256 $Destination).Hash -ne $Sha256) {
        throw "SHA-256 mismatch for $Url"
    }
}

function New-SolDirectory {
    param([string]$Directory)
    New-Item -ItemType Directory -Force -Path $Directory | Out-Null
}

function Expand-SolArchive {
    param([string]$Archive, [string]$Directory, [int]$StripComponents = 0)
    New-SolDirectory $Directory
    Invoke-SolNativeCommand tar.exe @('-xf', $Archive, '-C', $Directory, "--strip-components=$StripComponents")
}

$hostArchitecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
if ($hostArchitecture -ne $Architecture) {
    throw "Expected native $Architecture Windows, got $hostArchitecture"
}

if ($Architecture -eq 'arm64') {
    $processor = 'aarch64'
    $xmakeArchitecture = 'arm64'
    $xmakeAsset = 'arm64'
    $machine = 'ARM64'
    $llvmHash = '229e7ee3a76c1a8a1814691508bbd1671976262f7b63b9c260aeac3bad047bc6'
    $xmakeHash = 'fef3512cc9eafa68f243f9173d8dae6928a783a3f539a1754c8e37a973b7008c'
} else {
    $processor = 'x86_64'
    $xmakeArchitecture = 'x86_64'
    $xmakeAsset = 'win64'
    $machine = 'AMD64'
    $llvmHash = '3a8a99a53ba23f48e8f9c41214e3170a97aeb1b0b7d9dd2eb4e2c514669a2797'
    $xmakeHash = 'f8171a7132e9a7f6bf00e587fc6709266b179d3ada80a5c23a6731eee1af6974'
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$work = [System.IO.Path]::GetFullPath($WorkDirectory)
New-SolDirectory $work

$llvmRelease = '20261215'
$llvmName = "llvm-mingw-$llvmRelease-ucrt-$processor"
$llvmArchive = Join-Path $work "$llvmName.zip"
Get-SolVerifiedFile "https://github.com/mstorsjo/llvm-mingw/releases/download/$llvmRelease/$llvmName.zip" $llvmArchive $llvmHash
Expand-SolArchive $llvmArchive $work
$llvm = Join-Path $work $llvmName
$bin = Join-Path $llvm 'bin'
$cc = Join-Path $bin "$processor-w64-mingw32-clang.exe"
$cxx = Join-Path $bin "$processor-w64-mingw32-clang++.exe"
$ar = Join-Path $bin 'llvm-ar.exe'
$readobj = Join-Path $bin 'llvm-readobj.exe'
$env:PATH = "$bin;$env:PATH"

$xmakeRelease = 'v3.1.3'
$xmake = Join-Path $work 'xmake.exe'
Get-SolVerifiedFile "https://github.com/xmake-io/xmake/releases/download/$xmakeRelease/xmake-bundle-$xmakeRelease.$xmakeAsset.exe" $xmake $xmakeHash
$env:XMAKE_STATS = 'false'
$env:XMAKE_GLOBALDIR = Join-Path $work 'xmake-global'
$env:XMAKE_CONFIGDIR = Join-Path $work 'xmake-config'
Invoke-SolNativeCommand $cc @('--version')
Invoke-SolNativeCommand $xmake @('--version')

$luaSource = Join-Path $work 'lua-src'
$luaPrefix = Join-Path $work 'lua'
$luaInclude = Join-Path $luaPrefix 'include'
$luaLibrary = Join-Path $luaPrefix 'lib'
New-SolDirectory $luaInclude
New-SolDirectory $luaLibrary
$luaArchive = Join-Path $work 'lua.tar.gz'
if ($Runtime -eq 'lua55') {
    $luaLink = 'lua'
    Get-SolVerifiedFile 'https://www.lua.org/ftp/lua-5.5.1.tar.gz' $luaArchive '1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce'
    Expand-SolArchive $luaArchive $luaSource 1
    $src = Join-Path $luaSource 'src'
    $objects = Join-Path $work 'lua-objects'
    New-SolDirectory $objects
    Push-Location $objects
    try {
        $sources = Get-ChildItem $src -Filter '*.c' |
            Where-Object Name -NotIn @('lua.c', 'luac.c') |
            ForEach-Object FullName
        Invoke-SolNativeCommand $cc (@('-O2', '-c') + $sources)
        Invoke-SolNativeCommand $ar (@('rcs', (Join-Path $luaLibrary 'liblua.a')) +
            (Get-ChildItem -Filter '*.o' | ForEach-Object FullName))
    } finally {
        Pop-Location
    }
} else {
    $luaLink = 'luajit'
    $revision = 'b82d612fe6d4d9901e63cb9fb9d7ddd201b03180'
    Get-SolVerifiedFile "https://codeload.github.com/LuaJIT/LuaJIT/tar.gz/$revision" $luaArchive 'f3d3ac2702e8fac5e7db30d8ac8092e5180113f769d6f5ae0ac88d1f79c2ae9e'
    Expand-SolArchive $luaArchive $luaSource 1
    $src = Join-Path $luaSource 'src'
    $msys = 'C:\msys64\usr\bin'
    $bash = Join-Path $msys 'bash.exe'
    $env:MSYSTEM = 'MSYS'
    $env:CHERE_INVOKING = '1'
    $env:MSYS2_PATH_TYPE = 'inherit'
    if (!(Test-Path (Join-Path $msys 'make.exe'))) {
        Invoke-SolNativeCommand $bash @('-lc', 'pacman -Sy --noconfirm --needed make')
    }

    $env:SOL_N_JIT_CC = "$processor-w64-mingw32-clang"
    Push-Location $luaSource
    try {
        Invoke-SolNativeCommand $bash @('--noprofile', '--norc', '-c',
            'export PATH=/usr/bin:$PATH; make -j4 BUILDMODE=static HOST_SYS=Windows HOST_MSYS=mingw TARGET_SYS=Windows "CC=$SOL_N_JIT_CC" "TARGET_AR=llvm-ar rcs" TARGET_STRIP=llvm-strip')
    } finally {
        Pop-Location
    }
    Copy-Item (Join-Path $src 'libluajit.a') $luaLibrary
    Copy-Item (Join-Path $src 'luajit.h') $luaInclude
}
foreach ($header in @('lua.h', 'lua.hpp', 'luaconf.h', 'lualib.h', 'lauxlib.h')) {
    Copy-Item (Join-Path $src $header) $luaInclude
}

$catchSource = Join-Path $work 'catch2-src'
$catchArchive = Join-Path $work 'catch2.zip'
$catchBuild = Join-Path $work 'catch2-build'
$catchPrefix = Join-Path $work 'catch2'
Get-SolVerifiedFile 'https://github.com/catchorg/Catch2/archive/refs/tags/v3.16.1.zip' $catchArchive '7509086e230246c393e82a4065b0c2b3b934c3f9e0572b7ab4927a74cf50efc0'
Expand-SolArchive $catchArchive $catchSource 1
Invoke-SolNativeCommand cmake @('-S', $catchSource, '-B', $catchBuild, '-G', 'Ninja',
    "-DCMAKE_CXX_COMPILER=$cxx", '-DCMAKE_BUILD_TYPE=Release', "-DCMAKE_INSTALL_PREFIX=$catchPrefix",
    '-DCMAKE_INSTALL_LIBDIR=lib', '-DBUILD_SHARED_LIBS=OFF', '-DBUILD_TESTING=OFF',
    '-DCATCH_INSTALL_DOCS=OFF', '-DCATCH_BUILD_TESTING=OFF', '-DCATCH_BUILD_EXAMPLES=OFF')
Invoke-SolNativeCommand cmake @('--build', $catchBuild, '--parallel', '4')
Invoke-SolNativeCommand cmake @('--install', $catchBuild)

function Assert-SolMachine {
    param([string]$Executable)
    $headers = Invoke-SolNativeCommand $readobj @('--file-headers', $Executable)
    if (!($headers -match "Machine: IMAGE_FILE_MACHINE_${machine}\b")) {
        throw "Wrong machine type in $Executable"
    }
}

$build = Join-Path $work 'regression'
$installed = Join-Path $work 'installed'
Push-Location $repoRoot
try {
    Invoke-SolNativeCommand $xmake @('f', '-c', '-y', '-p', 'mingw', '-a', $xmakeArchitecture,
        '-m', 'release', '-o', $build, "--mingw=$llvm", "--cc=$cc", "--cxx=$cxx", "--ld=$cxx",
        "--lua_runtime=$Runtime", "--lua_prefix=$luaPrefix", "--catch_prefix=$catchPrefix",
        '--regression=y', "--cppstd=cxx$CppStandard", '--pch=y', '--ldflags=-static')
    Invoke-SolNativeCommand $xmake @('build', '-j', '4')
    $executables = @(Get-ChildItem $build -Recurse -File -Filter '*.exe' |
        Where-Object { $_.Name -eq 'sol-smoke.exe' -or $_.Name -like 'sol2.tests.*.exe' })
    if ($executables.Count -ne 26) {
        throw "Expected 26 XMake checks, found $($executables.Count) executables"
    }
    foreach ($item in $executables) {
        Assert-SolMachine $item.FullName
    }
    Invoke-SolNativeCommand $xmake @('test', '-j', '2')
    $smokeOutput = Invoke-SolNativeCommand $xmake @('run', 'sol-smoke')
    $smokeOutput | Write-Host
    $expectedStandard = if ($CppStandard -eq '23') { '202302' } else { '202002' }
    if (!($smokeOutput -match "cplusplus=${expectedStandard}\b")) {
        throw "Smoke test did not report C++$CppStandard"
    }
    if ($CppStandard -eq '20') {
        Invoke-SolNativeCommand $xmake @('install', '-o', $installed, 'sol-n')
    }
} finally {
    Pop-Location
}

# Run the installed-header consumer once per architecture and runtime.
if ($CppStandard -ne '20') { return }

$consumer = Join-Path $work 'consumer.exe'
$consumerArguments = @('-std=c++17', '-O2', '-static', '-I', (Join-Path $installed 'include'),
    '-I', $luaInclude, (Join-Path $PSScriptRoot 'consumer.cpp'),
    (Join-Path $luaLibrary "lib$luaLink.a"), '-o', $consumer)
if ($Runtime -eq 'luajit') {
    $consumerArguments += @('-DSOL_N_EXPECT_JIT=1', '-DSOL_LUAJIT=1')
}
Invoke-SolNativeCommand $cxx $consumerArguments
Assert-SolMachine $consumer
Invoke-SolNativeCommand $consumer @()
Write-Host "Installed C++17 consumer passed on Windows $Architecture / $Runtime"
