import type { ReactNode } from 'react';
import { WorkspaceAttendanceProvider } from '@/shared/views/layout/workspace-attendance-provider';

export default function OwnerLayout({ children }: { children: ReactNode }) {
  return <WorkspaceAttendanceProvider>{children}</WorkspaceAttendanceProvider>;
}
