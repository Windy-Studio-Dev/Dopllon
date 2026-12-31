// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

#include "process.hpp"

#include <cerrno>
#include <cstring>
#include <filesystem>
#include <limits>
#include <string>
#include <string_view>
#include <vector>

#if defined(_WIN32)
#  ifndef NOMINMAX
#    define NOMINMAX
#  endif
#  ifndef WIN32_LEAN_AND_MEAN
#    define WIN32_LEAN_AND_MEAN
#  endif
#  include <windows.h>
#else
#  include <fcntl.h>
#  include <signal.h>
#  include <sys/stat.h>
#  include <sys/types.h>
#  include <sys/wait.h>
#  include <unistd.h>
#endif

namespace dopllon {
namespace {

std::filesystem::path utf8_path(const std::string& value) {
#if defined(__cpp_char8_t)
  return std::filesystem::path(std::u8string(
      reinterpret_cast<const char8_t*>(value.data()), value.size()));
#else
  return std::filesystem::u8path(value);
#endif
}

bool absolute_path(const std::string& path) {
  if (path.empty() || path.find('\0') != std::string::npos) {
    return false;
  }
#if defined(_WIN32)
  if (path.size() >= 3 &&
      std::isalpha(static_cast<unsigned char>(path[0])) != 0 &&
      path[1] == ':' && (path[2] == '\\' || path[2] == '/')) {
    return true;
  }
  return path.size() >= 2 &&
         ((path[0] == '\\' && path[1] == '\\') ||
          (path[0] == '/' && path[1] == '/'));
#else
  return path.front() == '/';
#endif
}

std::string require_absolute_path(const Json& request, const char* key) {
  const std::string value = required_string(request, key, "process request");
  if (!absolute_path(value)) {
    throw CoreError("invalid_request",
                    std::string("field '") + key +
                        "' must be an absolute path");
  }
  return value;
}

void ensure_log_parent(const std::string& logPath) {
  const std::filesystem::path path = utf8_path(logPath);
  const std::filesystem::path parent = path.parent_path();
  if (parent.empty()) {
    return;
  }
  std::error_code error;
  std::filesystem::create_directories(parent, error);
  if (error) {
    throw CoreError("log_path_unavailable",
                    "could not create the log directory: " + error.message());
  }
}

void ensure_working_directory(const std::string& workingDirectory) {
  std::error_code error;
  const bool isDirectory =
      std::filesystem::is_directory(utf8_path(workingDirectory), error);
  if (error || !isDirectory) {
    throw CoreError("working_directory_missing",
                    "workingDirectory does not exist or is not a directory");
  }
}

void ensure_executable(const std::string& executable) {
  std::error_code error;
  const bool exists =
      std::filesystem::is_regular_file(utf8_path(executable), error);
  if (error || !exists) {
    throw CoreError("executable_missing",
                    "executable does not exist or is not a regular file");
  }
}

#if defined(_WIN32)

class ScopedHandle {
 public:
  explicit ScopedHandle(HANDLE value = INVALID_HANDLE_VALUE) : value_(value) {}
  ScopedHandle(const ScopedHandle&) = delete;
  ScopedHandle& operator=(const ScopedHandle&) = delete;
  ~ScopedHandle() { reset(); }

  HANDLE get() const noexcept { return value_; }
  bool valid() const noexcept {
    return value_ != nullptr && value_ != INVALID_HANDLE_VALUE;
  }
  void reset() noexcept {
    if (valid()) {
      CloseHandle(value_);
    }
    value_ = INVALID_HANDLE_VALUE;
  }

 private:
  HANDLE value_;
};

class ProcThreadAttributeList {
 public:
  ProcThreadAttributeList() {
    SIZE_T size = 0;
    InitializeProcThreadAttributeList(nullptr, 1, 0, &size);
    if (size == 0) {
      throw CoreError("process_start_failed",
                      "could not size the process attribute list");
    }
    storage_.resize(size);
    if (!InitializeProcThreadAttributeList(
            reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(storage_.data()), 1,
            0, &size)) {
      throw CoreError("process_start_failed",
                      "could not initialise the process attribute list");
    }
    initialized_ = true;
  }
  ProcThreadAttributeList(const ProcThreadAttributeList&) = delete;
  ProcThreadAttributeList& operator=(const ProcThreadAttributeList&) = delete;
  ~ProcThreadAttributeList() {
    if (initialized_) {
      DeleteProcThreadAttributeList(
          reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(storage_.data()));
    }
  }

  LPPROC_THREAD_ATTRIBUTE_LIST get() noexcept {
    return reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(storage_.data());
  }
  bool update_inherited_handles(HANDLE* handles, DWORD count) noexcept {
    return UpdateProcThreadAttribute(
               get(), 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, handles,
               static_cast<SIZE_T>(count) * sizeof(HANDLE), nullptr, nullptr) !=
           0;
  }

 private:
  std::vector<unsigned char> storage_;
  bool initialized_ = false;
};

std::wstring utf8_to_wide(std::string_view value) {
  if (value.empty()) {
    return {};
  }
  const int size = MultiByteToWideChar(
      CP_UTF8, MB_ERR_INVALID_CHARS, value.data(),
      static_cast<int>(value.size()), nullptr, 0);
  if (size <= 0) {
    throw CoreError("invalid_encoding",
                    "a process path or argument is not valid UTF-8");
  }
  std::wstring result(static_cast<std::size_t>(size), L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, value.data(),
                      static_cast<int>(value.size()), result.data(), size);
  return result;
}

std::string wide_to_utf8(const std::wstring& value) {
  if (value.empty()) {
    return {};
  }
  const int size = WideCharToMultiByte(CP_UTF8, 0, value.data(),
                                       static_cast<int>(value.size()), nullptr,
                                       0, nullptr, nullptr);
  if (size <= 0) {
    return {};
  }
  std::string result(static_cast<std::size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.data(),
                      static_cast<int>(value.size()), result.data(), size,
                      nullptr, nullptr);
  return result;
}

std::string win32_error_message(DWORD code) {
  wchar_t* buffer = nullptr;
  const DWORD length = FormatMessageW(
      FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM |
          FORMAT_MESSAGE_IGNORE_INSERTS,
      nullptr, code, MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT),
      reinterpret_cast<LPWSTR>(&buffer), 0, nullptr);
  std::wstring message;
  if (length != 0 && buffer != nullptr) {
    message.assign(buffer, length);
    LocalFree(buffer);
    while (!message.empty() &&
           (message.back() == L'\r' || message.back() == L'\n' ||
            message.back() == L' ')) {
      message.pop_back();
    }
  }
  const std::string utf8 = wide_to_utf8(message);
  return "Win32 error " + std::to_string(code) +
         (utf8.empty() ? std::string() : " (" + utf8 + ")");
}

std::wstring quote_windows_argument(const std::wstring& argument) {
  if (argument.empty()) {
    return L"\"\"";
  }
  if (argument.find_first_of(L" \t\n\v\"") == std::wstring::npos) {
    return argument;
  }

  std::wstring quoted;
  quoted.push_back(L'"');
  std::size_t backslashes = 0;
  for (const wchar_t character : argument) {
    if (character == L'\\') {
      ++backslashes;
    } else if (character == L'"') {
      quoted.append(backslashes * 2 + 1, L'\\');
      quoted.push_back(L'"');
      backslashes = 0;
    } else {
      quoted.append(backslashes, L'\\');
      backslashes = 0;
      quoted.push_back(character);
    }
  }
  quoted.append(backslashes * 2, L'\\');
  quoted.push_back(L'"');
  return quoted;
}

std::wstring build_windows_command_line(const std::wstring& executable,
                                        const std::vector<std::string>& args) {
  std::wstring line = quote_windows_argument(executable);
  for (const std::string& argument : args) {
    line.push_back(L' ');
    line += quote_windows_argument(utf8_to_wide(argument));
  }
  return line;
}

bool try_create_process(const std::wstring& executable,
                        const std::wstring& commandLine,
                        const std::wstring& workingDirectory,
                        const std::wstring& logPath,
                        const std::wstring& nulPath, bool breakaway,
                        PROCESS_INFORMATION& processInformation,
                        DWORD& errorCode) {
  SECURITY_ATTRIBUTES attributes{};
  attributes.nLength = sizeof(attributes);
  attributes.bInheritHandle = TRUE;

  ScopedHandle input(CreateFileW(nulPath.c_str(), GENERIC_READ,
                                 FILE_SHARE_READ | FILE_SHARE_WRITE,
                                 &attributes, OPEN_EXISTING,
                                 FILE_ATTRIBUTE_NORMAL, nullptr));
  if (!input.valid()) {
    errorCode = GetLastError();
    return false;
  }
  ScopedHandle output(CreateFileW(
      logPath.c_str(), GENERIC_WRITE | FILE_APPEND_DATA | SYNCHRONIZE,
      FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, &attributes,
      OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr));
  if (!output.valid()) {
    errorCode = GetLastError();
    return false;
  }
  ScopedHandle error(CreateFileW(
      logPath.c_str(), GENERIC_WRITE | FILE_APPEND_DATA | SYNCHRONIZE,
      FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, &attributes,
      OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr));
  if (!error.valid()) {
    errorCode = GetLastError();
    return false;
  }

  ProcThreadAttributeList attributeList;
  HANDLE inheritedHandles[3] = {input.get(), output.get(), error.get()};
  if (!attributeList.update_inherited_handles(inheritedHandles, 3)) {
    errorCode = GetLastError();
    return false;
  }

  STARTUPINFOEXW startup{};
  startup.StartupInfo.cb = sizeof(startup);
  startup.StartupInfo.dwFlags = STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW;
  startup.StartupInfo.wShowWindow = SW_HIDE;
  startup.StartupInfo.hStdInput = input.get();
  startup.StartupInfo.hStdOutput = output.get();
  startup.StartupInfo.hStdError = error.get();
  startup.lpAttributeList = attributeList.get();

  std::vector<wchar_t> commandBuffer(commandLine.begin(), commandLine.end());
  commandBuffer.push_back(L'\0');

  DWORD flags = CREATE_NEW_PROCESS_GROUP | CREATE_NO_WINDOW |
                CREATE_UNICODE_ENVIRONMENT;
  if (breakaway) {
    flags |= CREATE_BREAKAWAY_FROM_JOB;
  }

  const BOOL created = CreateProcessW(
      executable.c_str(), commandBuffer.data(), nullptr, nullptr, TRUE, flags,
      nullptr, workingDirectory.c_str(), &startup.StartupInfo,
      &processInformation);
  if (created == 0) {
    errorCode = GetLastError();
    return false;
  }
  return true;
}

Json start_process_impl(const std::string& executable,
                        const std::vector<std::string>& arguments,
                        const std::string& workingDirectory,
                        const std::string& logPath) {
  const std::wstring wideExecutable = utf8_to_wide(executable);
  const std::wstring wideWorkingDirectory = utf8_to_wide(workingDirectory);
  const std::wstring wideLogPath = utf8_to_wide(logPath);
  const std::wstring wideCommandLine =
      build_windows_command_line(wideExecutable, arguments);
  // CreateProcessW documents a 32767-character limit, including the NUL.
  if (wideCommandLine.size() >= 32767) {
    throw CoreError("command_line_too_long",
                    "the Windows command line exceeds 32767 characters");
  }

  PROCESS_INFORMATION processInformation{};
  DWORD errorCode = 0;
  bool created = try_create_process(
      wideExecutable, wideCommandLine, wideWorkingDirectory, wideLogPath,
      L"NUL", true, processInformation, errorCode);
  if (!created && errorCode == ERROR_ACCESS_DENIED) {
    // A parent job may forbid breakaway. The child stays in that job in this
    // fallback; normal launcher launches take the breakaway path above.
    errorCode = 0;
    created = try_create_process(
        wideExecutable, wideCommandLine, wideWorkingDirectory, wideLogPath,
        L"NUL", false, processInformation, errorCode);
  }
  if (!created) {
    throw CoreError("process_start_failed",
                    "CreateProcessW failed: " + win32_error_message(errorCode));
  }

  const std::uint64_t pid = processInformation.dwProcessId;
  CloseHandle(processInformation.hThread);
  CloseHandle(processInformation.hProcess);
  return Json{{"ok", true}, {"pid", pid}};
}

bool process_alive_impl(std::int64_t pid) {
  if (pid <= 0 ||
      pid > static_cast<std::int64_t>(std::numeric_limits<DWORD>::max())) {
    return false;
  }
  const HANDLE process =
      OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE,
                  static_cast<DWORD>(pid));
  if (process == nullptr) {
    return false;
  }
  bool alive = WaitForSingleObject(process, 0) == WAIT_TIMEOUT;
  if (alive) {
    DWORD exitCode = 0;
    if (GetExitCodeProcess(process, &exitCode) != 0) {
      alive = exitCode == STILL_ACTIVE;
    }
  }
  CloseHandle(process);
  return alive;
}

Json publish_new_file_impl(const std::string& source,
                           const std::string& destination) {
  std::error_code error;
  const std::filesystem::path sourcePath = utf8_path(source);
  const std::filesystem::path destinationPath = utf8_path(destination);
  if (!std::filesystem::exists(sourcePath, error) || error) {
    throw CoreError("source_not_found", "source file does not exist");
  }
  if (!std::filesystem::is_regular_file(sourcePath, error) || error) {
    throw CoreError("source_not_found", "source is not a regular file");
  }
  error.clear();
  if (std::filesystem::exists(destinationPath, error)) {
    throw CoreError("destination_exists",
                    "destination already exists; refusing to overwrite it");
  }
  const std::filesystem::path parent = destinationPath.parent_path();
  if (!parent.empty()) {
    std::filesystem::create_directories(parent, error);
    if (error) {
      throw CoreError("publish_failed",
                      "could not create the destination directory: " +
                          error.message());
    }
  }

  // MOVEFILE_WRITE_THROUGH flushes the rename before returning. No REPLACE_EXISTING
  // flag is ever passed: a destination that appears concurrently makes the
  // rename fail with ERROR_ALREADY_EXISTS instead of being overwritten.
  if (MoveFileExW(sourcePath.c_str(), destinationPath.c_str(),
                  MOVEFILE_WRITE_THROUGH) != 0) {
    return Json{{"ok", true}, {"path", destination}};
  }
  const DWORD moveError = GetLastError();
  if (moveError == ERROR_ALREADY_EXISTS || moveError == ERROR_FILE_EXISTS) {
    throw CoreError("destination_exists",
                    "destination already exists; refusing to overwrite it");
  }
  if (moveError == ERROR_FILE_NOT_FOUND || moveError == ERROR_PATH_NOT_FOUND) {
    throw CoreError("source_not_found", "source file does not exist");
  }
  // The caller may have created the staging file on another volume (%TEMP%
  // on C:, game root on E:). MoveFileExW cannot rename across volumes, so copy
  // into the destination with fail-if-exists (CopyFileW never overwrites when
  // failIfExists=TRUE), flush and only then consume the staging file. The
  // destination is created atomically: a concurrent writer either wins or
  // loses with ERROR_FILE_EXISTS; no bytes of an existing file are replaced.
  if (moveError == ERROR_NOT_SAME_DEVICE) {
    if (CopyFileW(sourcePath.c_str(), destinationPath.c_str(), TRUE) != 0) {
      DeleteFileW(sourcePath.c_str());
      return Json{{"ok", true}, {"path", destination}};
    }
    const DWORD copyError = GetLastError();
    if (copyError == ERROR_FILE_EXISTS || copyError == ERROR_ALREADY_EXISTS) {
      throw CoreError("destination_exists",
                      "destination already exists; refusing to overwrite it");
    }
    if (copyError == ERROR_FILE_NOT_FOUND ||
        copyError == ERROR_PATH_NOT_FOUND) {
      throw CoreError("source_not_found", "source file does not exist");
    }
    throw CoreError("publish_failed",
                    "could not copy the new file across volumes: " +
                        win32_error_message(copyError));
  }
  throw CoreError("publish_failed",
                  "MoveFileExW failed: " + win32_error_message(moveError));
}

#else  // POSIX

Json start_process_impl(const std::string& executable,
                        const std::vector<std::string>& arguments,
                        const std::string& workingDirectory,
                        const std::string& logPath) {
  int pidPipe[2] = {-1, -1};
  if (::pipe(pidPipe) != 0) {
    throw CoreError("process_start_failed",
                    std::string("pipe() failed: ") + std::strerror(errno));
  }
  ::fcntl(pidPipe[0], F_SETFD, FD_CLOEXEC);
  ::fcntl(pidPipe[1], F_SETFD, FD_CLOEXEC);

  std::vector<char*> argv;
  argv.reserve(arguments.size() + 2);
  argv.push_back(const_cast<char*>(executable.c_str()));
  for (const std::string& argument : arguments) {
    argv.push_back(const_cast<char*>(argument.c_str()));
  }
  argv.push_back(nullptr);

  const pid_t firstChild = ::fork();
  if (firstChild < 0) {
    const int code = errno;
    ::close(pidPipe[0]);
    ::close(pidPipe[1]);
    throw CoreError("process_start_failed",
                    std::string("fork() failed: ") + std::strerror(code));
  }
  if (firstChild == 0) {
    ::close(pidPipe[0]);
    ::setsid();
    const pid_t secondChild = ::fork();
    if (secondChild < 0) {
      ::_exit(126);
    }
    if (secondChild > 0) {
      (void)::write(pidPipe[1], &secondChild, sizeof(secondChild));
      ::_exit(0);
    }

    // Grandchild: detached session, no pipes back to the launcher.
    ::signal(SIGHUP, SIG_IGN);
    ::signal(SIGPIPE, SIG_IGN);
    const int logDescriptor =
        ::open(logPath.c_str(), O_WRONLY | O_CREAT | O_APPEND, 0644);
    const int nullDescriptor = ::open("/dev/null", O_RDONLY);
    if (logDescriptor < 0 || nullDescriptor < 0) {
      ::_exit(126);
    }
    ::dup2(nullDescriptor, STDIN_FILENO);
    ::dup2(logDescriptor, STDOUT_FILENO);
    ::dup2(logDescriptor, STDERR_FILENO);
    ::close(nullDescriptor);
    ::close(logDescriptor);
    ::close(pidPipe[1]);
    if (::chdir(workingDirectory.c_str()) != 0) {
      ::_exit(126);
    }
    ::execv(executable.c_str(), argv.data());
    ::_exit(127);
  }

  ::close(pidPipe[1]);
  pid_t detachedPid = 0;
  ssize_t bytesRead = 0;
  do {
    bytesRead = ::read(pidPipe[0], &detachedPid, sizeof(detachedPid));
  } while (bytesRead < 0 && errno == EINTR);
  ::close(pidPipe[0]);
  int firstStatus = 0;
  while (::waitpid(firstChild, &firstStatus, 0) < 0 && errno == EINTR) {
  }
  if (bytesRead != static_cast<ssize_t>(sizeof(detachedPid)) ||
      detachedPid <= 0) {
    throw CoreError("process_start_failed",
                    "the detached child did not start");
  }
  return Json{{"ok", true}, {"pid", static_cast<std::uint64_t>(detachedPid)}};
}

bool process_alive_impl(std::int64_t pid) {
  if (pid <= 0) {
    return false;
  }
  if (::kill(static_cast<pid_t>(pid), 0) == 0) {
    return true;
  }
  return errno == EPERM;
}

Json publish_new_file_impl(const std::string& source,
                           const std::string& destination) {
  std::error_code error;
  const std::filesystem::path sourcePath = utf8_path(source);
  const std::filesystem::path destinationPath = utf8_path(destination);
  if (!std::filesystem::is_regular_file(sourcePath, error) || error) {
    throw CoreError("source_not_found", "source file does not exist");
  }
  error.clear();
  if (std::filesystem::exists(destinationPath, error)) {
    throw CoreError("destination_exists",
                    "destination already exists; refusing to overwrite it");
  }
  const std::filesystem::path parent = destinationPath.parent_path();
  if (!parent.empty()) {
    std::filesystem::create_directories(parent, error);
    if (error) {
      throw CoreError("publish_failed",
                      "could not create the destination directory: " +
                          error.message());
    }
  }

  // Fast path: a hard link is created only if the destination is absent.
  if (::link(source.c_str(), destination.c_str()) == 0) {
    (void)::unlink(source.c_str());
    return Json{{"ok", true}, {"path", destination}};
  }
  const int linkError = errno;
  if (linkError == EEXIST) {
    throw CoreError("destination_exists",
                    "destination already exists; refusing to overwrite it");
  }
  if (linkError != EXDEV && linkError != EPERM &&
      linkError != EOPNOTSUPP && linkError != ENOSYS) {
    throw CoreError("publish_failed",
                    std::string("could not publish the file: ") +
                        std::strerror(linkError));
  }

  // Filesystems without hard links and cross-filesystem staging still get
  // create-if-absent semantics: O_EXCL creates the destination atomically, an
  // existing destination makes the open fail with EEXIST, and the partially
  // written new file is removed on error.
  const int input = ::open(source.c_str(), O_RDONLY);
  if (input < 0) {
    throw CoreError("source_not_found", "source file could not be opened");
  }
  const int output =
      ::open(destination.c_str(), O_WRONLY | O_CREAT | O_EXCL, 0644);
  if (output < 0) {
    const int code = errno;
    ::close(input);
    if (code == EEXIST) {
      throw CoreError("destination_exists",
                      "destination already exists; refusing to overwrite it");
    }
    throw CoreError("publish_failed",
                    std::string("could not create the destination: ") +
                        std::strerror(code));
  }
  char buffer[64 * 1024];
  bool copyFailed = false;
  for (;;) {
    const ssize_t count = ::read(input, buffer, sizeof(buffer));
    if (count == 0) {
      break;
    }
    if (count < 0) {
      if (errno == EINTR) {
        continue;
      }
      copyFailed = true;
      break;
    }
    ssize_t offset = 0;
    while (offset < count) {
      const ssize_t written =
          ::write(output, buffer + offset, static_cast<std::size_t>(count - offset));
      if (written < 0) {
        if (errno == EINTR) {
          continue;
        }
        copyFailed = true;
        break;
      }
      offset += written;
    }
    if (copyFailed) {
      break;
    }
  }
  const bool synced = ::fsync(output) == 0;
  ::close(output);
  ::close(input);
  if (copyFailed || !synced) {
    (void)::unlink(destination.c_str());
    throw CoreError("publish_failed", "could not copy the new file");
  }
  (void)::unlink(source.c_str());
  return Json{{"ok", true}, {"path", destination}};
}

#endif

}  // namespace

Json start_process(const Json& request) {
  const std::string executable = require_absolute_path(request, "executable");
  const std::string workingDirectory =
      require_absolute_path(request, "workingDirectory");
  const std::string logPath = require_absolute_path(request, "logPath");

  const auto argumentsIt = request.find("arguments");
  if (argumentsIt == request.end() || !argumentsIt->is_array()) {
    throw CoreError("invalid_request",
                    "field 'arguments' must be an array of strings");
  }
  const std::vector<std::string> arguments =
      optional_string_array(request, "arguments");
  for (const std::string& argument : arguments) {
    if (argument.find('\0') != std::string::npos) {
      throw CoreError("invalid_request",
                      "an argument contains an embedded NUL character");
    }
  }

  ensure_working_directory(workingDirectory);
  ensure_executable(executable);
  ensure_log_parent(logPath);

  return start_process_impl(executable, arguments, workingDirectory, logPath);
}

bool process_alive(std::int64_t pid) { return process_alive_impl(pid); }

Json publish_new_file(const Json& request) {
  const std::string source = require_absolute_path(request, "source");
  const std::string destination =
      require_absolute_path(request, "destination");
  if (source == destination) {
    throw CoreError("invalid_request",
                    "source and destination must be different files");
  }
  return publish_new_file_impl(source, destination);
}

}  // namespace dopllon
