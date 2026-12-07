import { redirect } from 'next/navigation';
import { getAuthUser } from '@/modules/auth';
import { ChangePinView } from '@/modules/auth/views/change-pin.view';

export default async function ChangePinPage() {
  const user = await getAuthUser();
  if (!user) redirect('/login');
  if (user.mustChangePin) redirect('/choose-pin');
  return <ChangePinView />;
}
