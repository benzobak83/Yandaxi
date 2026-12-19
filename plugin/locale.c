#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <vise.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

#define VIEW(text) {text, sizeof(text) - 1}

static const vise_str_view_t request = VIEW("Yandaxi.locale.request.v1");
static const vise_str_view_t response = VIEW("Yandaxi.locale.response.v1");
static const vise_str_view_t russian = VIEW("\"ru\"");
static const vise_str_view_t english = VIEW("\"en\"");
static vise_handle_t subscription;
static vise_handle_t channel;
static const vise_str_view_t state_event = VIEW("Yandaxi.state.v1");
static const vise_str_view_t input_event = VIEW("Yandaxi.control.v1");

/* The companion creates both objects only while control is explicitly on.
 * No socket, blocking wait, filesystem or arbitrary input in the game. */
typedef struct {
    uint64_t published, queued;
    uint32_t length, action;
    uint64_t revision;
    char json[4064];
} exchange;
_Static_assert(sizeof(exchange)==4096, "Palmline layout");

static void VISE_CALL exchange_state(void *user, vise_str_view_t name, vise_str_view_t payload)
{
    (void)name;
    if (!payload.data || !payload.len || payload.len > 4064) return;
    HANDLE mapping = OpenFileMappingW(FILE_MAP_WRITE, FALSE, L"Local\\Palmline.Yandaxi.v1");
    if (!mapping) return;
    HANDLE lock = OpenMutexW(SYNCHRONIZE | MUTEX_MODIFY_STATE, FALSE, L"Local\\Palmline.Yandaxi.Lock.v1");
    exchange *box = MapViewOfFile(mapping, FILE_MAP_WRITE, 0, 0, sizeof(exchange));
    char command[48];
    int bytes = 0;
    if (box && lock) {
        DWORD status = WaitForSingleObject(lock, 0);
        if (status == WAIT_OBJECT_0 || status == WAIT_ABANDONED) {
            uint64_t now = GetTickCount64();
            if (status == WAIT_OBJECT_0 && box->action && box->action <= 9 && now-box->queued < 1200)
                bytes = snprintf(command,sizeof(command),"\"%llu:%u\"",(unsigned long long)box->revision,box->action);
            box->action = 0;
            memcpy(box->json, payload.data, payload.len);
            box->length = (uint32_t)payload.len;
            box->published = now;
            ReleaseMutex(lock);
        }
    }
    if (box) UnmapViewOfFile(box);
    if (lock) CloseHandle(lock);
    CloseHandle(mapping);
    if (bytes > 0 && (size_t)bytes < sizeof(command)) {
        const vise_host_api_v1 *host = user;
        vise_str_view_t data = {command, (size_t)bytes};
        (void)host->emit_event(host->ctx, input_event, data, VISE_EVENT_EMIT_DEFERRED);
    }
}

static vise_str_view_t selected_locale(void)
{
    /* Resolve from vodka.exe, independent of the working directory. */
    static const wchar_t suffix[] = L"plugins\\yandaxi-locale.ini";
    wchar_t path[MAX_PATH], value[8];
    DWORD length = GetModuleFileNameW(NULL, path, MAX_PATH);
    wchar_t *slash = length && length < MAX_PATH ? wcsrchr(path, L'\\') : NULL;
    if (slash && (size_t)(slash + 1 - path) + ARRAYSIZE(suffix) <= ARRAYSIZE(path)) {
        memcpy(slash + 1, suffix, sizeof(suffix));
        GetPrivateProfileStringW(L"Yandaxi", L"Language", L"", value, ARRAYSIZE(value), path);
        if (wcscmp(value, L"ru") == 0) return russian;
        if (wcscmp(value, L"en") == 0) return english;
    }
    return PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_RUSSIAN ? russian : english;
}

static void VISE_CALL report_locale(void *user, vise_str_view_t name, vise_str_view_t payload)
{
    const vise_host_api_v1 *host = user;
    const vise_str_view_t locale = selected_locale();

    (void)name;
    (void)payload;
    (void)host->emit_event(host->ctx, response, locale, VISE_EVENT_EMIT_DEFERRED);
}

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *host, vise_plugin_info_v1 *info)
{
    if (!info)
        return VISE_ERR_INVALID_ARG;
    if (!vise_host_compatible(host))
        return VISE_ERR_ABI_MISMATCH;

    const vise_plugin_info_v1 descriptor = {
        sizeof(descriptor), VISE_ABI_MAJOR, VISE_ABI_MINOR,
        VIEW("Yandaxi Locale"), VIEW("1.2.0"), VIEW("Yandaxi")
    };
    *info = descriptor;
    vise_status_t result = host->subscribe_event(host->ctx, request, report_locale, (void *)host, &subscription);
    if (result != VISE_OK) return result;
    result = host->subscribe_event(host->ctx, state_event, exchange_state, (void *)host, &channel);
    if (result != VISE_OK) (void)host->unsubscribe_event(host->ctx, subscription);
    return result;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *host)
{
    (void)host->unsubscribe_event(host->ctx, subscription);
    (void)host->unsubscribe_event(host->ctx, channel);
}
