export default function DashboardLoading() {
  return (
    <div className="max-w-7xl mx-auto space-y-6">
      {/* Header skeleton */}
      <div className="space-y-2.5">
        <div className="h-4 w-32 bg-[#E5E7EB] rounded-full animate-pulse" />
        <div className="flex items-center gap-2">
          <div className="h-6 w-6 bg-[#E5E7EB] rounded-lg animate-pulse" />
          <div className="h-7 w-56 bg-[#E5E7EB] rounded-lg animate-pulse" />
        </div>
        <div className="h-4 w-72 bg-[#E5E7EB] rounded-full animate-pulse" />
      </div>

      {/* Cards skeleton */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        {[1, 2, 3, 4].map(i => (
          <div key={i} className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-5 flex items-center gap-4">
            <div className="w-11 h-11 rounded-xl bg-[#F3F4F6] animate-pulse shrink-0" />
            <div className="flex-1 space-y-2">
              <div className="h-3 w-24 bg-[#F3F4F6] rounded-full animate-pulse" />
              <div className="h-6 w-20 bg-[#F3F4F6] rounded-lg animate-pulse" />
            </div>
          </div>
        ))}
      </div>

      {/* Table / list skeleton */}
      <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm overflow-hidden">
        <div className="divide-y divide-[#F3F4F6]">
          {Array.from({ length: 6 }).map((_, i) => (
            <div key={i} className="px-5 py-4 flex items-center gap-4">
              <div className="w-10 h-10 rounded-xl bg-[#F3F4F6] animate-pulse shrink-0" />
              <div className="flex-1 space-y-2">
                <div className="h-4 w-48 bg-[#F3F4F6] rounded-lg animate-pulse" />
                <div className="h-3 w-32 bg-[#F3F4F6] rounded-full animate-pulse" />
              </div>
              <div className="h-6 w-20 bg-[#F3F4F6] rounded-lg animate-pulse shrink-0" />
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
