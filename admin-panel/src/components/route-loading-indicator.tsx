'use client';

import { usePathname } from 'next/navigation';
import { useEffect, useState, useRef } from 'react';

export default function RouteLoadingIndicator() {
  const pathname = usePathname();
  const [loading, setLoading] = useState(false);
  const [progress, setProgress] = useState(0);
  const prevPathnameRef = useRef(pathname);
  const progressRef = useRef<number | null>(null);

  useEffect(() => {
    if (pathname !== prevPathnameRef.current) {
      prevPathnameRef.current = pathname;
      setLoading(true);
      setProgress(10);

      // Animate progress bar
      let p = 10;
      const step = () => {
        p += Math.random() * 15 + 5;
        if (p > 85) p = 85;
        setProgress(p);
        if (p < 85) {
          progressRef.current = window.setTimeout(step, 200);
        }
      };
      progressRef.current = window.setTimeout(step, 100);

      // Complete after a reasonable time
      const completeTimer = window.setTimeout(() => {
        setProgress(100);
        window.setTimeout(() => {
          setLoading(false);
          setProgress(0);
        }, 300);
      }, 600);

      return () => {
        if (progressRef.current) clearTimeout(progressRef.current);
        clearTimeout(completeTimer);
      };
    }
  }, [pathname]);

  if (!loading) return null;

  return (
    <div className="fixed top-0 left-0 right-0 z-[100]">
      <div className="h-1 bg-primary/10 w-full overflow-hidden">
        <div
          className="h-full bg-primary shadow-[0_0_10px_rgba(13,148,136,0.5)] transition-all duration-200 ease-out"
          style={{ width: `${progress}%` }}
        />
      </div>
    </div>
  );
}
