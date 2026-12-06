import { AppShell } from '@/shared/views/layout/app-shell';
import { SharedCatalogueBoardView } from '@/modules/catalogue';

export const metadata = {
  title: 'Catalogue | Owner Workspace | Mzuri Unisex Salon',
};

export default function OwnerCataloguePage() {
  return (
    <AppShell role="owner" userDisplayName="Owner" pageTitle="Catalogue">
      <SharedCatalogueBoardView userRole="owner" />
    </AppShell>
  );
}
