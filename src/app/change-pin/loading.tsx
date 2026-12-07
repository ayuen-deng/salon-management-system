export default function LoadingChangePin() {
  return (
    <main className="min-h-screen bg-slate-50 flex items-center justify-center p-4" aria-busy="true">
      <section className="w-full max-w-md rounded-2xl border border-slate-200 bg-white p-7 shadow-sm space-y-5">
        <div className="h-4 w-36 animate-pulse rounded bg-slate-200" />
        <div className="h-8 w-48 animate-pulse rounded bg-slate-200" />
        <div className="h-11 w-full animate-pulse rounded-lg bg-slate-100" />
        <div className="h-11 w-full animate-pulse rounded-lg bg-slate-100" />
      </section>
    </main>
  );
}
