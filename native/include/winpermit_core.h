/**
 * WinPermit Core - Native Windows Permission Manager
 *
 * This library provides low-level Windows security API functions
 * for managing DACLs (Discretionary Access Control Lists) and SIDs
 * (Security Identifiers) on files and folders.
 *
 * Copyright (c) 2024 WinPermit
 */

#ifndef WINPERMIT_CORE_H
#define WINPERMIT_CORE_H

#include <windows.h>
#include <aclapi.h>
#include <sddl.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifdef WINPERMIT_EXPORTS
    #define WINPERMIT_API __declspec(dllexport)
#else
    #define WINPERMIT_API __declspec(dllimport)
#endif

// ============================================================================
// Constants
// ============================================================================

#define WP_MAX_PATH 32768
#define WP_MAX_SID_STRING 256
#define WP_MAX_ACCOUNT_NAME 256
#define WP_MAX_DOMAIN_NAME 256
#define WP_MAX_ERROR_MSG 1024
#define WP_SNAPSHOT_MAGIC 0x57505353  // "WPSS"
#define WP_SNAPSHOT_VERSION 1

// ============================================================================
// Error Codes
// ============================================================================

typedef enum {
    WP_SUCCESS = 0,
    WP_ERROR_INVALID_PARAM = 1,
    WP_ERROR_ACCESS_DENIED = 2,
    WP_ERROR_INVALID_SID = 3,
    WP_ERROR_MEMORY_ALLOCATION = 4,
    WP_ERROR_DACL_OPERATION = 5,
    WP_ERROR_SNAPSHOT_FAILED = 6,
    WP_ERROR_RESTORE_FAILED = 7,
    WP_ERROR_PATH_NOT_FOUND = 8,
    WP_ERROR_FILE_OPERATION = 9,
    WP_ERROR_NOT_ELEVATED = 10,
    WP_ERROR_INVALID_SNAPSHOT = 11,
} WpErrorCode;

// ============================================================================
// ACE Types (matching Windows SDK)
// ============================================================================

#define WP_ACE_TYPE_ACCESS_ALLOWED 0
#define WP_ACE_TYPE_ACCESS_DENIED  1
#define WP_ACE_TYPE_SYSTEM_AUDIT   2

// ============================================================================
// ACE Flags (matching Windows SDK)
// ============================================================================

#define WP_ACE_FLAG_OBJECT_INHERIT         0x01
#define WP_ACE_FLAG_CONTAINER_INHERIT      0x02
#define WP_ACE_FLAG_NO_PROPAGATE_INHERIT   0x04
#define WP_ACE_FLAG_INHERIT_ONLY           0x08
#define WP_ACE_FLAG_INHERITED              0x10

// ============================================================================
// Common Access Masks
// ============================================================================

#define WP_ACCESS_FULL_CONTROL     0x001F01FF
#define WP_ACCESS_MODIFY           0x001301BF
#define WP_ACCESS_READ_EXECUTE     0x001200A9
#define WP_ACCESS_READ             0x00120089
#define WP_ACCESS_WRITE            0x00100116

// ============================================================================
// Structures
// ============================================================================

#pragma pack(push, 8)

/**
 * Access Control Entry representation for FFI
 */
typedef struct {
    wchar_t     sid_string[WP_MAX_SID_STRING];
    wchar_t     account_name[WP_MAX_ACCOUNT_NAME];
    wchar_t     domain_name[WP_MAX_DOMAIN_NAME];
    DWORD       access_mask;
    BYTE        ace_type;
    BYTE        ace_flags;
    BYTE        _padding[2];
} WpAceEntry;

/**
 * Permission information for a single path
 */
typedef struct {
    wchar_t     path[WP_MAX_PATH];
    wchar_t     owner_sid[WP_MAX_SID_STRING];
    wchar_t     owner_name[WP_MAX_ACCOUNT_NAME];
    wchar_t     owner_domain[WP_MAX_DOMAIN_NAME];
    wchar_t     group_sid[WP_MAX_SID_STRING];
    wchar_t     group_name[WP_MAX_ACCOUNT_NAME];
    wchar_t     group_domain[WP_MAX_DOMAIN_NAME];
    DWORD       ace_count;
    DWORD       _padding;
    WpAceEntry* aces;
} WpPermissionInfo;

/**
 * Snapshot header for file storage
 */
typedef struct {
    DWORD       magic;
    DWORD       version;
    wchar_t     snapshot_id[64];
    wchar_t     path[WP_MAX_PATH];
    wchar_t     timestamp[32];
    DWORD       security_descriptor_size;
    DWORD       flags;
    BYTE        checksum[32];
} WpSnapshotHeader;

/**
 * Snapshot data structure
 */
typedef struct {
    wchar_t     snapshot_id[64];
    wchar_t     path[WP_MAX_PATH];
    wchar_t     timestamp[32];
    wchar_t     description[256];
    DWORD       security_descriptor_size;
    DWORD       flags;
    BYTE*       security_descriptor;
} WpSnapshot;

/**
 * Bulk operation result item
 */
typedef struct {
    wchar_t     path[WP_MAX_PATH];
    WpErrorCode result;
    wchar_t     error_message[WP_MAX_ERROR_MSG];
} WpBulkResultItem;

/**
 * Progress callback data
 */
typedef struct {
    wchar_t     current_path[WP_MAX_PATH];
    DWORD       processed_count;
    DWORD       total_count;
    DWORD       success_count;
    DWORD       error_count;
} WpProgressInfo;

#pragma pack(pop)

// Progress callback function type
typedef void (*WpProgressCallback)(const WpProgressInfo* progress, void* user_data);

// ============================================================================
// Initialization and Utility Functions
// ============================================================================

/**
 * Initialize the WinPermit library
 */
WINPERMIT_API WpErrorCode WpInitialize(void);

/**
 * Cleanup and release resources
 */
WINPERMIT_API void WpCleanup(void);

/**
 * Check if the process is running with elevated privileges
 */
WINPERMIT_API BOOL WpIsElevated(void);

/**
 * Get the last error message
 */
WINPERMIT_API const wchar_t* WpGetLastErrorMessage(void);

/**
 * Get error message for a specific error code
 */
WINPERMIT_API const wchar_t* WpGetErrorMessage(WpErrorCode code);

// ============================================================================
// Permission Query Functions
// ============================================================================

/**
 * Get permissions for a file or folder
 *
 * @param path The file or folder path
 * @param out_info Pointer to receive the permission info (must be freed with WpFreePermissionInfo)
 * @return WP_SUCCESS on success, error code otherwise
 */
WINPERMIT_API WpErrorCode WpGetPermissions(
    const wchar_t* path,
    WpPermissionInfo** out_info
);

/**
 * Free permission info structure
 */
WINPERMIT_API void WpFreePermissionInfo(WpPermissionInfo* info);

/**
 * Check effective permissions for a specific user/group on a path
 */
WINPERMIT_API WpErrorCode WpGetEffectivePermissions(
    const wchar_t* path,
    const wchar_t* sid_string,
    DWORD* out_access_mask
);

// ============================================================================
// Permission Modification Functions
// ============================================================================

/**
 * Set permissions on a file or folder
 *
 * @param path The file or folder path
 * @param aces Array of ACE entries to apply
 * @param ace_count Number of ACEs in the array
 * @param replace_existing TRUE to replace existing DACL, FALSE to merge
 * @return WP_SUCCESS on success, error code otherwise
 */
WINPERMIT_API WpErrorCode WpSetPermissions(
    const wchar_t* path,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing
);

/**
 * Add a single ACE to existing DACL
 */
WINPERMIT_API WpErrorCode WpAddAce(
    const wchar_t* path,
    const wchar_t* sid_string,
    DWORD access_mask,
    BYTE ace_type,
    BYTE ace_flags
);

/**
 * Remove ACE by SID from DACL
 */
WINPERMIT_API WpErrorCode WpRemoveAce(
    const wchar_t* path,
    const wchar_t* sid_string
);

/**
 * Set permissions recursively on a folder and its contents
 */
WINPERMIT_API WpErrorCode WpSetPermissionsRecursive(
    const wchar_t* root_path,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing,
    WpProgressCallback callback,
    void* user_data
);

/**
 * Apply permissions to multiple paths (bulk operation)
 */
WINPERMIT_API WpErrorCode WpBulkSetPermissions(
    const wchar_t** paths,
    DWORD path_count,
    const WpAceEntry* aces,
    DWORD ace_count,
    BOOL replace_existing,
    WpBulkResultItem** out_results
);

/**
 * Free bulk result items
 */
WINPERMIT_API void WpFreeBulkResults(WpBulkResultItem* results, DWORD count);

// ============================================================================
// Inheritance Functions
// ============================================================================

/**
 * Enable permission inheritance from parent
 */
WINPERMIT_API WpErrorCode WpEnableInheritance(const wchar_t* path);

/**
 * Disable permission inheritance (convert inherited ACEs to explicit)
 */
WINPERMIT_API WpErrorCode WpDisableInheritance(
    const wchar_t* path,
    BOOL keep_inherited_aces
);

/**
 * Reset permissions to inherit from parent
 */
WINPERMIT_API WpErrorCode WpResetToInherited(const wchar_t* path);

// ============================================================================
// Owner/Group Functions
// ============================================================================

/**
 * Set the owner of a file or folder
 */
WINPERMIT_API WpErrorCode WpSetOwner(
    const wchar_t* path,
    const wchar_t* sid_string
);

/**
 * Set the primary group of a file or folder
 */
WINPERMIT_API WpErrorCode WpSetGroup(
    const wchar_t* path,
    const wchar_t* sid_string
);

/**
 * Take ownership of a file or folder (set current user as owner)
 */
WINPERMIT_API WpErrorCode WpTakeOwnership(const wchar_t* path);

// ============================================================================
// SID Functions
// ============================================================================

/**
 * Lookup account name from SID string
 */
WINPERMIT_API WpErrorCode WpLookupSid(
    const wchar_t* sid_string,
    wchar_t* out_account_name,
    DWORD account_name_size,
    wchar_t* out_domain_name,
    DWORD domain_name_size
);

/**
 * Get SID string from account name
 */
WINPERMIT_API WpErrorCode WpLookupAccountName(
    const wchar_t* system_name,
    const wchar_t* account_name,
    wchar_t* out_sid_string,
    DWORD sid_string_size
);

/**
 * Get well-known SID string
 */
WINPERMIT_API WpErrorCode WpGetWellKnownSid(
    WELL_KNOWN_SID_TYPE sid_type,
    wchar_t* out_sid_string,
    DWORD sid_string_size
);

/**
 * Validate a SID string
 */
WINPERMIT_API BOOL WpIsValidSid(const wchar_t* sid_string);

// ============================================================================
// Snapshot Functions
// ============================================================================

/**
 * Create a snapshot of current permissions
 *
 * @param path The file or folder path
 * @param description Optional description for the snapshot
 * @param out_snapshot Pointer to receive the snapshot (must be freed with WpFreeSnapshot)
 * @return WP_SUCCESS on success, error code otherwise
 */
WINPERMIT_API WpErrorCode WpCreateSnapshot(
    const wchar_t* path,
    const wchar_t* description,
    WpSnapshot** out_snapshot
);

/**
 * Restore permissions from a snapshot
 */
WINPERMIT_API WpErrorCode WpRestoreSnapshot(const WpSnapshot* snapshot);

/**
 * Save snapshot to file
 */
WINPERMIT_API WpErrorCode WpSaveSnapshotToFile(
    const WpSnapshot* snapshot,
    const wchar_t* file_path
);

/**
 * Load snapshot from file
 */
WINPERMIT_API WpErrorCode WpLoadSnapshotFromFile(
    const wchar_t* file_path,
    WpSnapshot** out_snapshot
);

/**
 * Free snapshot structure
 */
WINPERMIT_API void WpFreeSnapshot(WpSnapshot* snapshot);

/**
 * Get snapshot info without loading full data
 */
WINPERMIT_API WpErrorCode WpGetSnapshotInfo(
    const wchar_t* file_path,
    WpSnapshotHeader* out_header
);

#ifdef __cplusplus
}
#endif

#endif // WINPERMIT_CORE_H
