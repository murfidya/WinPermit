/**
 * WinPermit Core - Main Implementation
 *
 * Entry point and core functions for the WinPermit native library.
 */

#include "winpermit_core.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strsafe.h>
#include <objbase.h>
#include <time.h>

// ============================================================================
// Global State
// ============================================================================

static wchar_t g_last_error[WP_MAX_ERROR_MSG] = L"";
static BOOL g_initialized = FALSE;

// Error message lookup table
static const wchar_t* g_error_messages[] = {
    L"Success",                                     // WP_SUCCESS
    L"Invalid parameter",                           // WP_ERROR_INVALID_PARAM
    L"Access denied",                               // WP_ERROR_ACCESS_DENIED
    L"Invalid SID",                                 // WP_ERROR_INVALID_SID
    L"Memory allocation failed",                    // WP_ERROR_MEMORY_ALLOCATION
    L"DACL operation failed",                       // WP_ERROR_DACL_OPERATION
    L"Snapshot creation failed",                    // WP_ERROR_SNAPSHOT_FAILED
    L"Snapshot restore failed",                     // WP_ERROR_RESTORE_FAILED
    L"Path not found",                              // WP_ERROR_PATH_NOT_FOUND
    L"File operation failed",                       // WP_ERROR_FILE_OPERATION
    L"Elevation required",                          // WP_ERROR_NOT_ELEVATED
    L"Invalid snapshot file",                       // WP_ERROR_INVALID_SNAPSHOT
};

// ============================================================================
// Internal Helper Functions
// ============================================================================

static void WpSetLastError(const wchar_t* format, ...) {
    va_list args;
    va_start(args, format);
    StringCchVPrintfW(g_last_error, WP_MAX_ERROR_MSG, format, args);
    va_end(args);
}

static WpErrorCode MapWindowsError(DWORD win_error) {
    switch (win_error) {
        case ERROR_SUCCESS:
            return WP_SUCCESS;
        case ERROR_ACCESS_DENIED:
            return WP_ERROR_ACCESS_DENIED;
        case ERROR_FILE_NOT_FOUND:
        case ERROR_PATH_NOT_FOUND:
            return WP_ERROR_PATH_NOT_FOUND;
        case ERROR_INVALID_SID:
            return WP_ERROR_INVALID_SID;
        case ERROR_NOT_ENOUGH_MEMORY:
        case ERROR_OUTOFMEMORY:
            return WP_ERROR_MEMORY_ALLOCATION;
        default:
            return WP_ERROR_DACL_OPERATION;
    }
}

static void GenerateUUID(wchar_t* buffer, size_t buffer_size) {
    GUID guid;
    if (CoCreateGuid(&guid) == S_OK) {
        StringCchPrintfW(buffer, buffer_size,
            L"%08lX-%04X-%04X-%02X%02X-%02X%02X%02X%02X%02X%02X",
            guid.Data1, guid.Data2, guid.Data3,
            guid.Data4[0], guid.Data4[1], guid.Data4[2], guid.Data4[3],
            guid.Data4[4], guid.Data4[5], guid.Data4[6], guid.Data4[7]);
    }
}

static void GetTimestamp(wchar_t* buffer, size_t buffer_size) {
    time_t now = time(NULL);
    struct tm tm_now;
    localtime_s(&tm_now, &now);
    wcsftime(buffer, buffer_size, L"%Y-%m-%dT%H:%M:%S", &tm_now);
}

// ============================================================================
// Initialization Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpInitialize(void) {
    if (g_initialized) {
        return WP_SUCCESS;
    }

    // Initialize COM for GUID generation
    HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
    if (FAILED(hr) && hr != RPC_E_CHANGED_MODE) {
        WpSetLastError(L"Failed to initialize COM: 0x%08X", hr);
        return WP_ERROR_DACL_OPERATION;
    }

    g_initialized = TRUE;
    return WP_SUCCESS;
}

WINPERMIT_API void WpCleanup(void) {
    if (g_initialized) {
        CoUninitialize();
        g_initialized = FALSE;
    }
}

WINPERMIT_API BOOL WpIsElevated(void) {
    BOOL elevated = FALSE;
    HANDLE token = NULL;

    if (OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
        TOKEN_ELEVATION elevation;
        DWORD size = sizeof(elevation);

        if (GetTokenInformation(token, TokenElevation, &elevation, sizeof(elevation), &size)) {
            elevated = elevation.TokenIsElevated;
        }

        CloseHandle(token);
    }

    return elevated;
}

WINPERMIT_API const wchar_t* WpGetLastErrorMessage(void) {
    return g_last_error;
}

WINPERMIT_API const wchar_t* WpGetErrorMessage(WpErrorCode code) {
    if (code >= 0 && code <= WP_ERROR_INVALID_SNAPSHOT) {
        return g_error_messages[code];
    }
    return L"Unknown error";
}

// ============================================================================
// Permission Query Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpGetPermissions(
    const wchar_t* path,
    WpPermissionInfo** out_info
) {
    if (!path || !out_info) {
        WpSetLastError(L"Invalid parameters: path or out_info is NULL");
        return WP_ERROR_INVALID_PARAM;
    }

    *out_info = NULL;

    PSECURITY_DESCRIPTOR pSD = NULL;
    PACL pDacl = NULL;
    PSID pOwner = NULL;
    PSID pGroup = NULL;

    // Get security info
    DWORD result = GetNamedSecurityInfoW(
        path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION | OWNER_SECURITY_INFORMATION | GROUP_SECURITY_INFORMATION,
        &pOwner,
        &pGroup,
        &pDacl,
        NULL,
        &pSD
    );

    if (result != ERROR_SUCCESS) {
        WpSetLastError(L"GetNamedSecurityInfo failed with error %lu", result);
        return MapWindowsError(result);
    }

    // Allocate permission info
    WpPermissionInfo* info = (WpPermissionInfo*)calloc(1, sizeof(WpPermissionInfo));
    if (!info) {
        LocalFree(pSD);
        WpSetLastError(L"Failed to allocate memory for WpPermissionInfo");
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    // Copy path
    StringCchCopyW(info->path, WP_MAX_PATH, path);

    // Process owner SID
    if (pOwner && IsValidSid(pOwner)) {
        wchar_t* sidStr = NULL;
        if (ConvertSidToStringSidW(pOwner, &sidStr)) {
            StringCchCopyW(info->owner_sid, WP_MAX_SID_STRING, sidStr);
            LocalFree(sidStr);
        }

        DWORD nameSize = WP_MAX_ACCOUNT_NAME;
        DWORD domainSize = WP_MAX_DOMAIN_NAME;
        SID_NAME_USE sidUse;
        LookupAccountSidW(NULL, pOwner, info->owner_name, &nameSize,
                          info->owner_domain, &domainSize, &sidUse);
    }

    // Process group SID
    if (pGroup && IsValidSid(pGroup)) {
        wchar_t* sidStr = NULL;
        if (ConvertSidToStringSidW(pGroup, &sidStr)) {
            StringCchCopyW(info->group_sid, WP_MAX_SID_STRING, sidStr);
            LocalFree(sidStr);
        }

        DWORD nameSize = WP_MAX_ACCOUNT_NAME;
        DWORD domainSize = WP_MAX_DOMAIN_NAME;
        SID_NAME_USE sidUse;
        LookupAccountSidW(NULL, pGroup, info->group_name, &nameSize,
                          info->group_domain, &domainSize, &sidUse);
    }

    // Process DACL
    if (pDacl) {
        ACL_SIZE_INFORMATION aclSizeInfo;
        if (GetAclInformation(pDacl, &aclSizeInfo, sizeof(aclSizeInfo), AclSizeInformation)) {
            info->ace_count = aclSizeInfo.AceCount;

            if (info->ace_count > 0) {
                info->aces = (WpAceEntry*)calloc(info->ace_count, sizeof(WpAceEntry));
                if (!info->aces) {
                    LocalFree(pSD);
                    free(info);
                    WpSetLastError(L"Failed to allocate memory for ACEs");
                    return WP_ERROR_MEMORY_ALLOCATION;
                }

                for (DWORD i = 0; i < info->ace_count; i++) {
                    ACE_HEADER* pAceHeader = NULL;
                    if (GetAce(pDacl, i, (LPVOID*)&pAceHeader)) {
                        PSID aceSid = NULL;
                        DWORD accessMask = 0;

                        // Handle different ACE types
                        switch (pAceHeader->AceType) {
                            case ACCESS_ALLOWED_ACE_TYPE: {
                                ACCESS_ALLOWED_ACE* pAce = (ACCESS_ALLOWED_ACE*)pAceHeader;
                                aceSid = (PSID)&pAce->SidStart;
                                accessMask = pAce->Mask;
                                break;
                            }
                            case ACCESS_DENIED_ACE_TYPE: {
                                ACCESS_DENIED_ACE* pAce = (ACCESS_DENIED_ACE*)pAceHeader;
                                aceSid = (PSID)&pAce->SidStart;
                                accessMask = pAce->Mask;
                                break;
                            }
                            default:
                                continue;
                        }

                        if (aceSid && IsValidSid(aceSid)) {
                            // Convert SID to string
                            wchar_t* sidStr = NULL;
                            if (ConvertSidToStringSidW(aceSid, &sidStr)) {
                                StringCchCopyW(info->aces[i].sid_string, WP_MAX_SID_STRING, sidStr);
                                LocalFree(sidStr);
                            }

                            // Resolve account name
                            DWORD nameSize = WP_MAX_ACCOUNT_NAME;
                            DWORD domainSize = WP_MAX_DOMAIN_NAME;
                            SID_NAME_USE sidUse;
                            LookupAccountSidW(NULL, aceSid,
                                              info->aces[i].account_name, &nameSize,
                                              info->aces[i].domain_name, &domainSize,
                                              &sidUse);

                            info->aces[i].access_mask = accessMask;
                            info->aces[i].ace_type = pAceHeader->AceType;
                            info->aces[i].ace_flags = pAceHeader->AceFlags;
                        }
                    }
                }
            }
        }
    }

    LocalFree(pSD);
    *out_info = info;
    return WP_SUCCESS;
}

WINPERMIT_API void WpFreePermissionInfo(WpPermissionInfo* info) {
    if (info) {
        if (info->aces) {
            free(info->aces);
        }
        free(info);
    }
}

WINPERMIT_API WpErrorCode WpGetEffectivePermissions(
    const wchar_t* path,
    const wchar_t* sid_string,
    DWORD* out_access_mask
) {
    if (!path || !sid_string || !out_access_mask) {
        return WP_ERROR_INVALID_PARAM;
    }

    *out_access_mask = 0;

    // Convert SID string to SID
    PSID pSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pSid)) {
        WpSetLastError(L"Invalid SID string: %s", sid_string);
        return WP_ERROR_INVALID_SID;
    }

    PSECURITY_DESCRIPTOR pSD = NULL;
    PACL pDacl = NULL;

    DWORD result = GetNamedSecurityInfoW(
        path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL,
        &pDacl,
        NULL,
        &pSD
    );

    if (result != ERROR_SUCCESS) {
        LocalFree(pSid);
        return MapWindowsError(result);
    }

    // Build trustee
    TRUSTEE_W trustee;
    BuildTrusteeWithSidW(&trustee, pSid);

    // Get effective rights
    ACCESS_MASK accessMask = 0;
    result = GetEffectiveRightsFromAclW(pDacl, &trustee, &accessMask);

    LocalFree(pSD);
    LocalFree(pSid);

    if (result != ERROR_SUCCESS) {
        return MapWindowsError(result);
    }

    *out_access_mask = accessMask;
    return WP_SUCCESS;
}

// ============================================================================
// Permission Modification Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpSetPermissions(
    const wchar_t* path,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing
) {
    if (!path) {
        WpSetLastError(L"Path is NULL");
        return WP_ERROR_INVALID_PARAM;
    }

    if (ace_count > 0 && !aces) {
        WpSetLastError(L"ACEs array is NULL but ace_count > 0");
        return WP_ERROR_INVALID_PARAM;
    }

    // Convert SIDs and calculate ACL size
    PSID* sids = NULL;
    DWORD aclSize = sizeof(ACL);

    if (ace_count > 0) {
        sids = (PSID*)calloc(ace_count, sizeof(PSID));
        if (!sids) {
            return WP_ERROR_MEMORY_ALLOCATION;
        }

        for (DWORD i = 0; i < ace_count; i++) {
            if (!ConvertStringSidToSidW(aces[i].sid_string, &sids[i])) {
                WpSetLastError(L"Invalid SID at index %lu: %s", i, aces[i].sid_string);
                for (DWORD j = 0; j < i; j++) {
                    LocalFree(sids[j]);
                }
                free(sids);
                return WP_ERROR_INVALID_SID;
            }
            aclSize += sizeof(ACCESS_ALLOWED_ACE) - sizeof(DWORD) + GetLengthSid(sids[i]);
        }
    }

    // Allocate and initialize ACL
    PACL pNewDacl = (PACL)LocalAlloc(LPTR, aclSize);
    if (!pNewDacl) {
        if (sids) {
            for (DWORD i = 0; i < ace_count; i++) {
                if (sids[i]) LocalFree(sids[i]);
            }
            free(sids);
        }
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    if (!InitializeAcl(pNewDacl, aclSize, ACL_REVISION)) {
        WpSetLastError(L"InitializeAcl failed: %lu", GetLastError());
        LocalFree(pNewDacl);
        if (sids) {
            for (DWORD i = 0; i < ace_count; i++) {
                if (sids[i]) LocalFree(sids[i]);
            }
            free(sids);
        }
        return WP_ERROR_DACL_OPERATION;
    }

    // Add ACEs
    for (DWORD i = 0; i < ace_count; i++) {
        BOOL success = FALSE;

        if (aces[i].ace_type == ACCESS_ALLOWED_ACE_TYPE) {
            success = AddAccessAllowedAceEx(
                pNewDacl,
                ACL_REVISION,
                aces[i].ace_flags,
                aces[i].access_mask,
                sids[i]
            );
        } else if (aces[i].ace_type == ACCESS_DENIED_ACE_TYPE) {
            success = AddAccessDeniedAceEx(
                pNewDacl,
                ACL_REVISION,
                aces[i].ace_flags,
                aces[i].access_mask,
                sids[i]
            );
        }

        if (!success) {
            WpSetLastError(L"Failed to add ACE at index %lu: %lu", i, GetLastError());
            LocalFree(pNewDacl);
            for (DWORD j = 0; j < ace_count; j++) {
                if (sids[j]) LocalFree(sids[j]);
            }
            free(sids);
            return WP_ERROR_DACL_OPERATION;
        }
    }

    // Apply the new DACL
    SECURITY_INFORMATION secInfo = DACL_SECURITY_INFORMATION;
    if (replace_existing) {
        secInfo |= PROTECTED_DACL_SECURITY_INFORMATION;
    }

    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        secInfo,
        NULL,
        NULL,
        pNewDacl,
        NULL
    );

    // Cleanup
    LocalFree(pNewDacl);
    if (sids) {
        for (DWORD i = 0; i < ace_count; i++) {
            if (sids[i]) LocalFree(sids[i]);
        }
        free(sids);
    }

    if (result != ERROR_SUCCESS) {
        WpSetLastError(L"SetNamedSecurityInfo failed: %lu", result);
        return MapWindowsError(result);
    }

    return WP_SUCCESS;
}

WINPERMIT_API WpErrorCode WpAddAce(
    const wchar_t* path,
    const wchar_t* sid_string,
    DWORD access_mask,
    BYTE ace_type,
    BYTE ace_flags
) {
    if (!path || !sid_string) {
        return WP_ERROR_INVALID_PARAM;
    }

    // Get current DACL
    PSECURITY_DESCRIPTOR pSD = NULL;
    PACL pOldDacl = NULL;

    DWORD result = GetNamedSecurityInfoW(
        path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL,
        &pOldDacl,
        NULL,
        &pSD
    );

    if (result != ERROR_SUCCESS) {
        return MapWindowsError(result);
    }

    // Convert SID string
    PSID pSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pSid)) {
        LocalFree(pSD);
        return WP_ERROR_INVALID_SID;
    }

    // Create explicit access
    EXPLICIT_ACCESS_W ea;
    ZeroMemory(&ea, sizeof(ea));
    ea.grfAccessPermissions = access_mask;
    ea.grfAccessMode = (ace_type == ACCESS_ALLOWED_ACE_TYPE) ? GRANT_ACCESS : DENY_ACCESS;
    ea.grfInheritance = ace_flags;
    ea.Trustee.TrusteeForm = TRUSTEE_IS_SID;
    ea.Trustee.TrusteeType = TRUSTEE_IS_UNKNOWN;
    ea.Trustee.ptstrName = (LPWSTR)pSid;

    // Create new DACL
    PACL pNewDacl = NULL;
    result = SetEntriesInAclW(1, &ea, pOldDacl, &pNewDacl);

    if (result != ERROR_SUCCESS) {
        LocalFree(pSD);
        LocalFree(pSid);
        return WP_ERROR_DACL_OPERATION;
    }

    // Apply new DACL
    result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL,
        pNewDacl,
        NULL
    );

    LocalFree(pSD);
    LocalFree(pSid);
    LocalFree(pNewDacl);

    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

WINPERMIT_API WpErrorCode WpRemoveAce(
    const wchar_t* path,
    const wchar_t* sid_string
) {
    if (!path || !sid_string) {
        return WP_ERROR_INVALID_PARAM;
    }

    // Get current security info
    PSECURITY_DESCRIPTOR pSD = NULL;
    PACL pDacl = NULL;

    DWORD result = GetNamedSecurityInfoW(
        path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL,
        &pDacl,
        NULL,
        &pSD
    );

    if (result != ERROR_SUCCESS) {
        return MapWindowsError(result);
    }

    // Convert target SID
    PSID pTargetSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pTargetSid)) {
        LocalFree(pSD);
        return WP_ERROR_INVALID_SID;
    }

    // Find and remove matching ACEs
    if (pDacl) {
        ACL_SIZE_INFORMATION aclInfo;
        if (GetAclInformation(pDacl, &aclInfo, sizeof(aclInfo), AclSizeInformation)) {
            // Remove from end to avoid index shifting
            for (int i = (int)aclInfo.AceCount - 1; i >= 0; i--) {
                ACE_HEADER* pAce = NULL;
                if (GetAce(pDacl, i, (LPVOID*)&pAce)) {
                    PSID aceSid = NULL;

                    if (pAce->AceType == ACCESS_ALLOWED_ACE_TYPE) {
                        aceSid = (PSID)&((ACCESS_ALLOWED_ACE*)pAce)->SidStart;
                    } else if (pAce->AceType == ACCESS_DENIED_ACE_TYPE) {
                        aceSid = (PSID)&((ACCESS_DENIED_ACE*)pAce)->SidStart;
                    }

                    if (aceSid && EqualSid(aceSid, pTargetSid)) {
                        DeleteAce(pDacl, i);
                    }
                }
            }
        }
    }

    // Apply modified DACL
    result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL,
        pDacl,
        NULL
    );

    LocalFree(pSD);
    LocalFree(pTargetSid);

    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

// ============================================================================
// Inheritance Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpEnableInheritance(const wchar_t* path) {
    if (!path) return WP_ERROR_INVALID_PARAM;

    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION | UNPROTECTED_DACL_SECURITY_INFORMATION,
        NULL, NULL, NULL, NULL
    );

    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

WINPERMIT_API WpErrorCode WpDisableInheritance(
    const wchar_t* path,
    BOOL keep_inherited_aces
) {
    if (!path) return WP_ERROR_INVALID_PARAM;

    // Get current DACL
    PSECURITY_DESCRIPTOR pSD = NULL;
    PACL pDacl = NULL;

    DWORD result = GetNamedSecurityInfoW(
        path, SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION,
        NULL, NULL, &pDacl, NULL, &pSD
    );

    if (result != ERROR_SUCCESS) {
        return MapWindowsError(result);
    }

    SECURITY_INFORMATION secInfo = DACL_SECURITY_INFORMATION | PROTECTED_DACL_SECURITY_INFORMATION;

    // Apply with protection
    result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        secInfo,
        NULL, NULL,
        keep_inherited_aces ? pDacl : NULL,
        NULL
    );

    LocalFree(pSD);
    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

WINPERMIT_API WpErrorCode WpResetToInherited(const wchar_t* path) {
    if (!path) return WP_ERROR_INVALID_PARAM;

    // Set empty DACL with inheritance enabled
    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION | UNPROTECTED_DACL_SECURITY_INFORMATION,
        NULL, NULL, NULL, NULL
    );

    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

// ============================================================================
// Owner/Group Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpSetOwner(
    const wchar_t* path,
    const wchar_t* sid_string
) {
    if (!path || !sid_string) return WP_ERROR_INVALID_PARAM;

    PSID pSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pSid)) {
        return WP_ERROR_INVALID_SID;
    }

    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        OWNER_SECURITY_INFORMATION,
        pSid, NULL, NULL, NULL
    );

    LocalFree(pSid);
    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

WINPERMIT_API WpErrorCode WpSetGroup(
    const wchar_t* path,
    const wchar_t* sid_string
) {
    if (!path || !sid_string) return WP_ERROR_INVALID_PARAM;

    PSID pSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pSid)) {
        return WP_ERROR_INVALID_SID;
    }

    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        GROUP_SECURITY_INFORMATION,
        NULL, pSid, NULL, NULL
    );

    LocalFree(pSid);
    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

WINPERMIT_API WpErrorCode WpTakeOwnership(const wchar_t* path) {
    if (!path) return WP_ERROR_INVALID_PARAM;

    // Enable SE_TAKE_OWNERSHIP_NAME privilege
    HANDLE hToken = NULL;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &hToken)) {
        return WP_ERROR_ACCESS_DENIED;
    }

    TOKEN_PRIVILEGES tp;
    tp.PrivilegeCount = 1;
    tp.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;

    if (!LookupPrivilegeValueW(NULL, SE_TAKE_OWNERSHIP_NAME, &tp.Privileges[0].Luid)) {
        CloseHandle(hToken);
        return WP_ERROR_ACCESS_DENIED;
    }

    AdjustTokenPrivileges(hToken, FALSE, &tp, sizeof(tp), NULL, NULL);
    CloseHandle(hToken);

    // Get current user SID
    HANDLE hProcessToken = NULL;
    OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &hProcessToken);

    DWORD tokenInfoSize = 0;
    GetTokenInformation(hProcessToken, TokenUser, NULL, 0, &tokenInfoSize);

    TOKEN_USER* pTokenUser = (TOKEN_USER*)LocalAlloc(LPTR, tokenInfoSize);
    GetTokenInformation(hProcessToken, TokenUser, pTokenUser, tokenInfoSize, &tokenInfoSize);

    CloseHandle(hProcessToken);

    // Set owner
    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)path,
        SE_FILE_OBJECT,
        OWNER_SECURITY_INFORMATION,
        pTokenUser->User.Sid, NULL, NULL, NULL
    );

    LocalFree(pTokenUser);
    return (result == ERROR_SUCCESS) ? WP_SUCCESS : MapWindowsError(result);
}

// ============================================================================
// SID Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpLookupSid(
    const wchar_t* sid_string,
    wchar_t* out_account_name,
    DWORD account_name_size,
    wchar_t* out_domain_name,
    DWORD domain_name_size
) {
    if (!sid_string || !out_account_name || !out_domain_name) {
        return WP_ERROR_INVALID_PARAM;
    }

    PSID pSid = NULL;
    if (!ConvertStringSidToSidW(sid_string, &pSid)) {
        return WP_ERROR_INVALID_SID;
    }

    SID_NAME_USE sidUse;
    BOOL result = LookupAccountSidW(
        NULL, pSid,
        out_account_name, &account_name_size,
        out_domain_name, &domain_name_size,
        &sidUse
    );

    LocalFree(pSid);
    return result ? WP_SUCCESS : WP_ERROR_INVALID_SID;
}

WINPERMIT_API WpErrorCode WpLookupAccountName(
    const wchar_t* system_name,
    const wchar_t* account_name,
    wchar_t* out_sid_string,
    DWORD sid_string_size
) {
    if (!account_name || !out_sid_string) {
        return WP_ERROR_INVALID_PARAM;
    }

    BYTE sidBuffer[SECURITY_MAX_SID_SIZE];
    PSID pSid = (PSID)sidBuffer;
    DWORD sidSize = SECURITY_MAX_SID_SIZE;
    wchar_t domainName[256];
    DWORD domainSize = 256;
    SID_NAME_USE sidUse;

    if (!LookupAccountNameW(system_name, account_name, pSid, &sidSize,
                            domainName, &domainSize, &sidUse)) {
        return WP_ERROR_INVALID_SID;
    }

    wchar_t* sidStr = NULL;
    if (!ConvertSidToStringSidW(pSid, &sidStr)) {
        return WP_ERROR_INVALID_SID;
    }

    StringCchCopyW(out_sid_string, sid_string_size, sidStr);
    LocalFree(sidStr);

    return WP_SUCCESS;
}

WINPERMIT_API WpErrorCode WpGetWellKnownSid(
    WELL_KNOWN_SID_TYPE sid_type,
    wchar_t* out_sid_string,
    DWORD sid_string_size
) {
    if (!out_sid_string) {
        return WP_ERROR_INVALID_PARAM;
    }

    BYTE sidBuffer[SECURITY_MAX_SID_SIZE];
    PSID pSid = (PSID)sidBuffer;
    DWORD sidSize = SECURITY_MAX_SID_SIZE;

    if (!CreateWellKnownSid(sid_type, NULL, pSid, &sidSize)) {
        return WP_ERROR_INVALID_SID;
    }

    wchar_t* sidStr = NULL;
    if (!ConvertSidToStringSidW(pSid, &sidStr)) {
        return WP_ERROR_INVALID_SID;
    }

    StringCchCopyW(out_sid_string, sid_string_size, sidStr);
    LocalFree(sidStr);

    return WP_SUCCESS;
}

WINPERMIT_API BOOL WpIsValidSid(const wchar_t* sid_string) {
    if (!sid_string) return FALSE;

    PSID pSid = NULL;
    BOOL valid = ConvertStringSidToSidW(sid_string, &pSid);
    if (pSid) LocalFree(pSid);

    return valid;
}

// ============================================================================
// DLL Entry Point
// ============================================================================

BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    switch (fdwReason) {
        case DLL_PROCESS_ATTACH:
            DisableThreadLibraryCalls(hinstDLL);
            break;
        case DLL_PROCESS_DETACH:
            if (lpvReserved == NULL) {
                WpCleanup();
            }
            break;
    }
    return TRUE;
}
