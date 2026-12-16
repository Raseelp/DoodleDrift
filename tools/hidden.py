"""hidden.py <timeout s> <exe> <args...>: runs a program on a Windows desktop of its own, so its windows never show or take focus."""
import sys, ctypes as C, subprocess, tempfile, os, msvcrt
from ctypes import wintypes as W
u, k = C.WinDLL('user32', use_last_error=True), C.WinDLL('kernel32', use_last_error=True)
u.CreateDesktopW.restype = W.HANDLE
u.CreateDesktopW.argtypes = [W.LPCWSTR, W.LPCWSTR, C.c_void_p, W.DWORD, W.DWORD, C.c_void_p]
class SI(C.Structure):
    _fields_ = [('cb', W.DWORD), ('r', W.LPWSTR), ('lpDesktop', W.LPWSTR), ('t', W.LPWSTR)] + [(n, W.DWORD) for n in 'x y xs ys xc yc fa flags'.split()] + [('show', W.WORD), ('r2', W.WORD), ('r3', C.c_void_p), ('i', W.HANDLE), ('o', W.HANDLE), ('e', W.HANDLE)]
class PI(C.Structure):
    _fields_ = [('p', W.HANDLE), ('t', W.HANDLE), ('pid', W.DWORD), ('tid', W.DWORD)]
name = 'ddtest%d' % os.getpid()
desk = u.CreateDesktopW(name, None, None, 0, 0x10000000, None)
if not desk: sys.exit('no desktop %d' % C.get_last_error())
log = tempfile.TemporaryFile(); h = msvcrt.get_osfhandle(log.fileno()); os.set_handle_inheritable(h, True)
si = SI(); si.cb = C.sizeof(SI); si.lpDesktop = name; si.flags = 0x100; si.o = si.e = h
pi = PI()
k.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, C.c_void_p, C.c_void_p, W.BOOL, W.DWORD, C.c_void_p, W.LPCWSTR, C.c_void_p, C.c_void_p]
if not k.CreateProcessW(None, C.create_unicode_buffer(subprocess.list2cmdline(sys.argv[2:])), None, None, True, 0x08000000, None, None, C.byref(si), C.byref(pi)): sys.exit('no process %d' % C.get_last_error())
k.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
if k.WaitForSingleObject(pi.p, int(float(sys.argv[1]) * 1000)): subprocess.run(['taskkill', '/F', '/T', '/PID', str(pi.pid)], capture_output=True)
rc = W.DWORD(); k.GetExitCodeProcess.argtypes = [W.HANDLE, C.c_void_p]; k.GetExitCodeProcess(pi.p, C.byref(rc))
log.seek(0); sys.stdout.buffer.write(log.read()); sys.exit(rc.value & 0xff)
