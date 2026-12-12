# Compile with Windows PowerShell 5.1 on a Windows DSC-capable build agent.
Configuration PilotPolicy {
    param(
        [Parameter(Mandatory)][string] $PolicyName,
        [Parameter(Mandatory)][bool] $AllowGiphy,
        [Parameter(Mandatory)][bool] $AllowStickers,
        [Parameter(Mandatory)][guid] $ApplicationId,
        [Parameter(Mandatory)][string] $TenantId,
        [Parameter(Mandatory)][string] $CertificateThumbprint
    )
    Import-DscResource -ModuleName Microsoft365DSC -ModuleVersion '2.26.1202.1' -Name TeamsMessagingPolicy
    Node localhost {
        TeamsMessagingPolicy PilotMessaging {
            Identity = $PolicyName
            Ensure = 'Present'
            AllowGiphy = $AllowGiphy
            AllowStickers = $AllowStickers
            ApplicationId = $ApplicationId
            TenantId = $TenantId
            CertificateThumbprint = $CertificateThumbprint
        }
    }
}
