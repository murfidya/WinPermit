/**
 * WinPermit Core - Snapshot Manager
 *
 * Handles creation, storage, and restoration of permission snapshots
 * for undo functionality.
 */

#include "winpermit_core.h"
#include <stdio.h>
#include <stdlib.h>
#include <strsafe.h>
#include <objbase.h>
#include <time.h>
#include <bcrypt.h>

#pragma comment(lib, "bcrypt.lib")

// ============================================================================
// Internal Helper Functions
// ============================================================================

static void GenerateSnapshotUUID(wchar_t* buffer, size_t buffer_size) {
    GUID guid;
    if (CoCreateGuid(&guid) == S_OK) {
        StringCchPrintfW(buffer, buffer_size,
            L"%08lX-%04X-%04X-%02X%02X-%02X%02X%02X%02X%02X%02X",
            guid.Data1, guid.Data2, guid.Data3,
            guid.Data4[0], guid.Data4[1], guid.Data4[2], guid.Data4[3],
            guid.Data4[4], guid.Data4[5], guid.Data4[6], guid.Data4[7]);
    }
}

static void GetSnapshotTimestamp(wchar_t* buffer, size_t buffer_size) {
    time_t now = time(NULL);
    struct tm tm_now;
    localtime_s(&tm_now, &now);
    wcsftime(buffer, buffer_size, L"%Y-%m-%dT%H:%M:%S", &tm_now);
}

static BOOL ComputeSHA256(const BYTE* data, DWORD dataSize, BYTE* hash) {
    BCRYPT_ALG_HANDLE hAlg = NULL;
    BCRYPT_HASH_HANDLE hHash = NULL;
    BOOL success = FALSE;

    if (BCryptOpenAlgorithmProvider(&hAlg, BCRYPT_SHA256_ALGORITHM, NULL, 0) == 0) {
        if (BCryptCreateHash(hAlg, &hHash, NULL, 0, NULL, 0, 0) == 0) {
            if (BCryptHashData(hHash, (PUCHAR)data, dataSize, 0) == 0) {
                if (BCryptFinishHash(hHash, hash, 32, 0) == 0) {
                    success = TRUE;
                }
            }
            BCryptDestroyHash(hHash);
        }
        BCryptCloseAlgorithmProvider(hAlg, 0);
    }

    return success;
}

// ============================================================================
// Snapshot Functions
// ============================================================================

WINPERMIT_API WpErrorCode WpCreateSnapshot(
    const wchar_t* path,
    const wchar_t* description,
    WpSnapshot** out_snapshot
) {
    if (!path || !out_snapshot) {
        return WP_ERROR_INVALID_PARAM;
    }

    *out_snapshot = NULL;

    // Get current security descriptor
    PSECURITY_DESCRIPTOR pSD = NULL;
    DWORD result = GetNamedSecurityInfoW(
        path,
        SE_FILE_OBJECT,
        DACL_SECURITY_INFORMATION | OWNER_SECURITY_INFORMATION | GROUP_SECURITY_INFORMATION,
        NULL, NULL, NULL, NULL,
        &pSD
    );

    if (result != ERROR_SUCCESS) {
        if (result == ERROR_FILE_NOT_FOUND || result == ERROR_PATH_NOT_FOUND) {
            return WP_ERROR_PATH_NOT_FOUND;
        }
        if (result == ERROR_ACCESS_DENIED) {
            return WP_ERROR_ACCESS_DENIED;
        }
        return WP_ERROR_SNAPSHOT_FAILED;
    }

    // Convert to self-relative format
    DWORD sdSize = 0;
    MakeSelfRelativeSD(pSD, NULL, &sdSize);

    if (sdSize == 0) {
        LocalFree(pSD);
        return WP_ERROR_SNAPSHOT_FAILED;
    }

    PSECURITY_DESCRIPTOR pSelfRelativeSD = (PSECURITY_DESCRIPTOR)LocalAlloc(LPTR, sdSize);
    if (!pSelfRelativeSD) {
        LocalFree(pSD);
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    if (!MakeSelfRelativeSD(pSD, pSelfRelativeSD, &sdSize)) {
        LocalFree(pSD);
        LocalFree(pSelfRelativeSD);
        return WP_ERROR_SNAPSHOT_FAILED;
    }

    LocalFree(pSD);

    // Allocate snapshot structure
    WpSnapshot* snapshot = (WpSnapshot*)calloc(1, sizeof(WpSnapshot));
    if (!snapshot) {
        LocalFree(pSelfRelativeSD);
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    // Generate UUID
    GenerateSnapshotUUID(snapshot->snapshot_id, 64);

    // Copy path
    StringCchCopyW(snapshot->path, WP_MAX_PATH, path);

    // Generate timestamp
    GetSnapshotTimestamp(snapshot->timestamp, 32);

    // Copy description if provided
    if (description) {
        StringCchCopyW(snapshot->description, 256, description);
    }

    // Store security descriptor
    snapshot->security_descriptor_size = sdSize;
    snapshot->security_descriptor = (BYTE*)malloc(sdSize);
    if (!snapshot->security_descriptor) {
        LocalFree(pSelfRelativeSD);
        free(snapshot);
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    memcpy(snapshot->security_descriptor, pSelfRelativeSD, sdSize);
    LocalFree(pSelfRelativeSD);

    *out_snapshot = snapshot;
    return WP_SUCCESS;
}

WINPERMIT_API WpErrorCode WpRestoreSnapshot(const WpSnapshot* snapshot) {
    if (!snapshot || !snapshot->security_descriptor) {
        return WP_ERROR_INVALID_PARAM;
    }

    // Validate security descriptor
    PSECURITY_DESCRIPTOR pSD = (PSECURITY_DESCRIPTOR)snapshot->security_descriptor;
    if (!IsValidSecurityDescriptor(pSD)) {
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    // Get DACL from security descriptor
    PACL pDacl = NULL;
    BOOL daclPresent = FALSE;
    BOOL daclDefaulted = FALSE;

    if (!GetSecurityDescriptorDacl(pSD, &daclPresent, &pDacl, &daclDefaulted)) {
        return WP_ERROR_RESTORE_FAILED;
    }

    // Get owner
    PSID pOwner = NULL;
    BOOL ownerDefaulted = FALSE;
    GetSecurityDescriptorOwner(pSD, &pOwner, &ownerDefaulted);

    // Get group
    PSID pGroup = NULL;
    BOOL groupDefaulted = FALSE;
    GetSecurityDescriptorGroup(pSD, &pGroup, &groupDefaulted);

    // Restore security info
    SECURITY_INFORMATION secInfo = 0;
    if (daclPresent) secInfo |= DACL_SECURITY_INFORMATION;
    if (pOwner) secInfo |= OWNER_SECURITY_INFORMATION;
    if (pGroup) secInfo |= GROUP_SECURITY_INFORMATION;

    if (secInfo == 0) {
        return WP_ERROR_RESTORE_FAILED;
    }

    DWORD result = SetNamedSecurityInfoW(
        (LPWSTR)snapshot->path,
        SE_FILE_OBJECT,
        secInfo,
        pOwner,
        pGroup,
        daclPresent ? pDacl : NULL,
        NULL
    );

    if (result != ERROR_SUCCESS) {
        if (result == ERROR_ACCESS_DENIED) {
            return WP_ERROR_ACCESS_DENIED;
        }
        return WP_ERROR_RESTORE_FAILED;
    }

    return WP_SUCCESS;
}

WINPERMIT_API WpErrorCode WpSaveSnapshotToFile(
    const WpSnapshot* snapshot,
    const wchar_t* file_path
) {
    if (!snapshot || !file_path || !snapshot->security_descriptor) {
        return WP_ERROR_INVALID_PARAM;
    }

    HANDLE hFile = CreateFileW(
        file_path,
        GENERIC_WRITE,
        0,
        NULL,
        CREATE_ALWAYS,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    );

    if (hFile == INVALID_HANDLE_VALUE) {
        return WP_ERROR_FILE_OPERATION;
    }

    // Build header
    WpSnapshotHeader header;
    ZeroMemory(&header, sizeof(header));
    header.magic = WP_SNAPSHOT_MAGIC;
    header.version = WP_SNAPSHOT_VERSION;
    StringCchCopyW(header.snapshot_id, 64, snapshot->snapshot_id);
    StringCchCopyW(header.path, WP_MAX_PATH, snapshot->path);
    StringCchCopyW(header.timestamp, 32, snapshot->timestamp);
    header.security_descriptor_size = snapshot->security_descriptor_size;
    header.flags = snapshot->flags;

    // Compute checksum
    ComputeSHA256(snapshot->security_descriptor,
                  snapshot->security_descriptor_size,
                  header.checksum);

    DWORD bytesWritten;
    BOOL success = TRUE;

    // Write header
    success = success && WriteFile(hFile, &header, sizeof(header), &bytesWritten, NULL);

    // Write description
    success = success && WriteFile(hFile, snapshot->description, sizeof(snapshot->description), &bytesWritten, NULL);

    // Write security descriptor
    success = success && WriteFile(hFile, snapshot->security_descriptor,
                                   snapshot->security_descriptor_size, &bytesWritten, NULL);

    CloseHandle(hFile);

    if (!success) {
        DeleteFileW(file_path);
        return WP_ERROR_FILE_OPERATION;
    }

    return WP_SUCCESS;
}

WINPERMIT_API WpErrorCode WpLoadSnapshotFromFile(
    const wchar_t* file_path,
    WpSnapshot** out_snapshot
) {
    if (!file_path || !out_snapshot) {
        return WP_ERROR_INVALID_PARAM;
    }

    *out_snapshot = NULL;

    HANDLE hFile = CreateFileW(
        file_path,
        GENERIC_READ,
        FILE_SHARE_READ,
        NULL,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    );

    if (hFile == INVALID_HANDLE_VALUE) {
        return WP_ERROR_PATH_NOT_FOUND;
    }

    DWORD bytesRead;
    WpSnapshotHeader header;

    // Read header
    if (!ReadFile(hFile, &header, sizeof(header), &bytesRead, NULL) ||
        bytesRead != sizeof(header)) {
        CloseHandle(hFile);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    // Validate magic and version
    if (header.magic != WP_SNAPSHOT_MAGIC || header.version != WP_SNAPSHOT_VERSION) {
        CloseHandle(hFile);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    // Allocate snapshot
    WpSnapshot* snapshot = (WpSnapshot*)calloc(1, sizeof(WpSnapshot));
    if (!snapshot) {
        CloseHandle(hFile);
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    // Copy header data
    StringCchCopyW(snapshot->snapshot_id, 64, header.snapshot_id);
    StringCchCopyW(snapshot->path, WP_MAX_PATH, header.path);
    StringCchCopyW(snapshot->timestamp, 32, header.timestamp);
    snapshot->security_descriptor_size = header.security_descriptor_size;
    snapshot->flags = header.flags;

    // Read description
    if (!ReadFile(hFile, snapshot->description, sizeof(snapshot->description), &bytesRead, NULL)) {
        CloseHandle(hFile);
        free(snapshot);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    // Allocate and read security descriptor
    snapshot->security_descriptor = (BYTE*)malloc(header.security_descriptor_size);
    if (!snapshot->security_descriptor) {
        CloseHandle(hFile);
        free(snapshot);
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    if (!ReadFile(hFile, snapshot->security_descriptor,
                  header.security_descriptor_size, &bytesRead, NULL) ||
        bytesRead != header.security_descriptor_size) {
        CloseHandle(hFile);
        free(snapshot->security_descriptor);
        free(snapshot);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    CloseHandle(hFile);

    // Verify checksum
    BYTE computedHash[32];
    if (!ComputeSHA256(snapshot->security_descriptor,
                       snapshot->security_descriptor_size, computedHash) ||
        memcmp(computedHash, header.checksum, 32) != 0) {
        free(snapshot->security_descriptor);
        free(snapshot);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    *out_snapshot = snapshot;
    return WP_SUCCESS;
}

WINPERMIT_API void WpFreeSnapshot(WpSnapshot* snapshot) {
    if (snapshot) {
        if (snapshot->security_descriptor) {
            free(snapshot->security_descriptor);
        }
        free(snapshot);
    }
}

WINPERMIT_API WpErrorCode WpGetSnapshotInfo(
    const wchar_t* file_path,
    WpSnapshotHeader* out_header
) {
    if (!file_path || !out_header) {
        return WP_ERROR_INVALID_PARAM;
    }

    HANDLE hFile = CreateFileW(
        file_path,
        GENERIC_READ,
        FILE_SHARE_READ,
        NULL,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        NULL
    );

    if (hFile == INVALID_HANDLE_VALUE) {
        return WP_ERROR_PATH_NOT_FOUND;
    }

    DWORD bytesRead;
    if (!ReadFile(hFile, out_header, sizeof(WpSnapshotHeader), &bytesRead, NULL) ||
        bytesRead != sizeof(WpSnapshotHeader)) {
        CloseHandle(hFile);
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    CloseHandle(hFile);

    // Validate
    if (out_header->magic != WP_SNAPSHOT_MAGIC ||
        out_header->version != WP_SNAPSHOT_VERSION) {
        return WP_ERROR_INVALID_SNAPSHOT;
    }

    return WP_SUCCESS;
}

// ============================================================================
// Recursive and Bulk Operations
// ============================================================================

static WpErrorCode ProcessDirectoryRecursive(
    const wchar_t* root_path,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing,
    WpProgressCallback callback,
    void* user_data,
    WpProgressInfo* progress
) {
    wchar_t search_path[WP_MAX_PATH];
    StringCchPrintfW(search_path, WP_MAX_PATH, L"%s\\*", root_path);

    WIN32_FIND_DATAW findData;
    HANDLE hFind = FindFirstFileW(search_path, &findData);

    if (hFind == INVALID_HANDLE_VALUE) {
        return WP_ERROR_PATH_NOT_FOUND;
    }

    WpErrorCode lastError = WP_SUCCESS;

    do {
        // Skip . and ..
        if (wcscmp(findData.cFileName, L".") == 0 ||
            wcscmp(findData.cFileName, L"..") == 0) {
            continue;
        }

        wchar_t full_path[WP_MAX_PATH];
        StringCchPrintfW(full_path, WP_MAX_PATH, L"%s\\%s", root_path, findData.cFileName);

        // Update progress
        progress->processed_count++;
        StringCchCopyW(progress->current_path, WP_MAX_PATH, full_path);

        // Apply permissions
        WpErrorCode result = WpSetPermissions(full_path, aces, ace_count, replace_existing);

        if (result == WP_SUCCESS) {
            progress->success_count++;
        } else {
            progress->error_count++;
            lastError = result;
        }

        // Report progress
        if (callback) {
            callback(progress, user_data);
        }

        // Recurse into directories
        if (findData.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
            ProcessDirectoryRecursive(full_path, aces, ace_count, replace_existing,
                                      callback, user_data, progress);
        }

    } while (FindNextFileW(hFind, &findData));

    FindClose(hFind);
    return lastError;
}

WINPERMIT_API WpErrorCode WpSetPermissionsRecursive(
    const wchar_t* root_path,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing,
    WpProgressCallback callback,
    void* user_data
) {
    if (!root_path) {
        return WP_ERROR_INVALID_PARAM;
    }

    WpProgressInfo progress;
    ZeroMemory(&progress, sizeof(progress));

    // Apply to root first
    WpErrorCode result = WpSetPermissions(root_path, aces, ace_count, replace_existing);

    if (result == WP_SUCCESS) {
        progress.success_count++;
    } else {
        progress.error_count++;
    }

    progress.processed_count = 1;
    StringCchCopyW(progress.current_path, WP_MAX_PATH, root_path);

    if (callback) {
        callback(&progress, user_data);
    }

    // Check if it's a directory
    DWORD attrs = GetFileAttributesW(root_path);
    if (attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_DIRECTORY)) {
        ProcessDirectoryRecursive(root_path, aces, ace_count, replace_existing,
                                  callback, user_data, &progress);
    }

    return (progress.error_count == 0) ? WP_SUCCESS : WP_ERROR_DACL_OPERATION;
}

WINPERMIT_API WpErrorCode WpBulkSetPermissions(
    const wchar_t** paths,
    DWORD path_count,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing,
    WpBulkResultItem** out_results
) {
    if (!paths || path_count == 0 || !out_results) {
        return WP_ERROR_INVALID_PARAM;
    }

    *out_results = (WpBulkResultItem*)calloc(path_count, sizeof(WpBulkResultItem));
    if (!*out_results) {
        return WP_ERROR_MEMORY_ALLOCATION;
    }

    DWORD errorCount = 0;

    for (DWORD i = 0; i < path_count; i++) {
        StringCchCopyW((*out_results)[i].path, WP_MAX_PATH, paths[i]);

        WpErrorCode result = WpSetPermissions(paths[i], aces, ace_count, replace_existing);
        (*out_results)[i].result = result;

        if (result != WP_SUCCESS) {
            StringCchCopyW((*out_results)[i].error_message, WP_MAX_ERROR_MSG,
                          WpGetErrorMessage(result));
            errorCount++;
        }
    }

    return (errorCount == 0) ? WP_SUCCESS : WP_ERROR_DACL_OPERATION;
}

WINPERMIT_API void WpFreeBulkResults(WpBulkResultItem* results, DWORD count) {
    if (results) {
        free(results);
    }
}
