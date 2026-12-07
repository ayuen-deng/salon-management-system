import type { ReactNode } from 'react';
import { AttendanceProvider } from '@/shared/lib/attendance-context';

export function WorkspaceAttendanceProvider({ children }: { children: ReactNode }) {
  return <AttendanceProvider>{children}</AttendanceProvider>;
}
