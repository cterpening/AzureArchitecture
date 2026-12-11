Set-StrictMode -Version Latest

# A standard domain user can open a deviceless mapping and query the network identity.
# WNetAddConnection2 uses the signed-in user's credentials with a null password.
if (-not ('AzureFilesHybrid.Network' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace AzureFilesHybrid {
    public static class Network {
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct Resource {
            public int Scope, Type, DisplayType, Usage;
            public string LocalName, RemoteName, Comment, Provider;
        }
        [DllImport("mpr.dll", CharSet=CharSet.Unicode)]
        private static extern int WNetAddConnection2(ref Resource resource, string password, string user, int flags);
        [DllImport("mpr.dll", CharSet=CharSet.Unicode)]
        private static extern int WNetGetUser(string resource, StringBuilder user, ref int length);

        public static int Connect(string share, string user) {
            var resource = new Resource { Type=1, RemoteName=share };
            return WNetAddConnection2(ref resource, null, user, 0);
        }
        public static string User(string share) {
            int size = 1024;
            var name = new StringBuilder(size);
            int code = WNetGetUser(share, name, ref size);
            if (code != 0) throw new System.ComponentModel.Win32Exception(code);
            return name.ToString();
        }
    }
}
'@
}

function New-ProbeAcl {
    param([string]$AdminSid, [string]$ContributorSid, [string]$ReaderSid)

    $rights = [ordered]@{}
    foreach ($entry in @(@($AdminSid, 'FullControl'), @($ContributorSid, 'Modify'), @($ReaderSid, 'ReadAndExecute'))) {
        $sid = [System.Security.Principal.SecurityIdentifier]::new($entry[0])
        if ($rights.Contains($sid.Value)) { throw 'Supply three distinct group SIDs.' }
        $rights[$sid.Value] = $entry[1]
    }
    $acl = [System.Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($entry in $rights.GetEnumerator()) {
        $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
            [System.Security.Principal.SecurityIdentifier]::new($entry.Key), $entry.Value,
            'ContainerInherit, ObjectInherit', 'None', 'Allow')
        $acl.AddAccessRule($rule)
    }
    return $acl
}

function Initialize-Probe {
    param([string]$Folder, [guid]$RunId, [string]$AdminSid, [string]$ContributorSid, [string]$ReaderSid)

    $acl = New-ProbeAcl $AdminSid $ContributorSid $ReaderSid
    $directory = [System.IO.DirectoryInfo]::new($Folder)
    if (-not $directory.Exists) {
        # Supply the protected ACL when creating this new directory.
        if ($PSVersionTable.PSEdition -eq 'Desktop') {
            $directory.Create($acl)
        } else {
            [System.IO.FileSystemAclExtensions]::Create($directory, $acl)
        }
    }
    if ((Get-Item -LiteralPath $Folder -ErrorAction Stop).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw 'The probe folder must be an ordinary directory.'
    }
    $actual = Get-Acl -LiteralPath $Folder -ErrorAction Stop
    $signatures = {
        param($security)
        $security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object {
            '{0}|{1}|{2}|{3}|{4}' -f $_.IdentityReference, $_.FileSystemRights, $_.InheritanceFlags, $_.PropagationFlags, $_.AccessControlType
        } | Sort-Object
    }
    if (-not $actual.AreAccessRulesProtected -or (Compare-Object (& $signatures $acl) (& $signatures $actual))) {
        throw 'Existing folder permissions differ. Choose a new run ID or investigate the existing folder.'
    }
    $path = Join-Path $Folder 'access.txt'
    try {
        $stream = [IO.File]::Open($path, 'CreateNew', 'Write', 'None')
    } catch [System.IO.IOException] {
        if (($_.Exception.GetBaseException().HResult -band 0xffff) -notin 80,183) { throw }
        if ((Get-Item -LiteralPath $path -ErrorAction Stop).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'The probe file must be an ordinary file.'
        }
        if (([IO.File]::ReadAllLines($path) | Select-Object -First 1) -ne "read-$RunId") {
            throw 'Existing content differs. Choose a new run ID.'
        }
        return
    }
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes("read-$RunId" + [Environment]::NewLine)
        $stream.Write($bytes, 0, $bytes.Length)
    } finally { $stream.Dispose() }
}

function Assert-AccessDenied {
    param([scriptblock]$Operation)
    try { $null = & $Operation } catch {
        $reason = $_.Exception.GetBaseException()
        if ($reason -is [UnauthorizedAccessException] -or ($reason.HResult -band 0xffff) -eq 5) { return }
        throw
    }
    throw 'Access succeeded where permission should have been denied.'
}

function Test-ProbeAccess {
    param([string]$Folder, [guid]$RunId, [ValidateSet('Reader','Contributor','Denied')][string]$Mode)
    $path = Join-Path $Folder 'access.txt'
    if ($Mode -eq 'Denied') {
        Assert-AccessDenied { [IO.File]::ReadAllLines($path) }
        return
    }
    $lines = [IO.File]::ReadAllLines($path)
    if ($lines.Count -eq 0 -or $lines[0] -ne "read-$RunId") { throw 'Expected probe file was not readable.' }
    $marker = "writer-$RunId"
    if ($Mode -eq 'Reader') {
        if ($marker -notin $lines) { throw 'Run the contributor check before checking the reader.' }
        Assert-AccessDenied { [IO.File]::Open($path, 'Open', 'Write', 'ReadWrite').Dispose() }
        return
    }
    # Opening for append proves write access on every run. Add the marker only once.
    $stream = [IO.File]::Open($path, 'Append', 'Write', 'Read')
    try {
        if ($marker -notin $lines) {
            $bytes = [Text.Encoding]::UTF8.GetBytes($marker + [Environment]::NewLine)
            $stream.Write($bytes, 0, $bytes.Length)
        }
    } finally { $stream.Dispose() }
    if ($marker -notin [IO.File]::ReadAllLines($path)) { throw 'Contributor write did not persist.' }
}

Export-ModuleMember -Function Initialize-Probe, Test-ProbeAccess, Assert-AccessDenied, New-ProbeAcl
