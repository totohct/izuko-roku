import { useEffect, useRef } from "react";
import type { DanmakuItem } from "../types";

interface Props {
  comments: DanmakuItem[];
  currentTime: number;
  paused: boolean;
  enabled: boolean;
}

interface ActiveTrackItem {
  text: string;
  color: string;
  x: number;
  lane: number;
  speed: number;
}

export function DanmakuCanvas({ comments, currentTime, paused, enabled }: Props) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const stateRef = useRef({
    nextIdx: 0,
    lastTime: 0,
    active: [] as ActiveTrackItem[],
    laneFreeAt: [0, 0, 0, 0, 0, 0],
  });

  useEffect(() => {
    stateRef.current = {
      nextIdx: 0,
      lastTime: 0,
      active: [],
      laneFreeAt: [0, 0, 0, 0, 0, 0],
    };
  }, [comments]);

  useEffect(() => {
    const st = stateRef.current;
    if (Math.abs(currentTime - st.lastTime) > 3.5) {
      st.active = [];
      st.laneFreeAt = [0, 0, 0, 0, 0, 0];
      st.nextIdx = comments.findIndex((c) => c.time >= currentTime - 0.5);
      if (st.nextIdx < 0) st.nextIdx = comments.length;
    }
    st.lastTime = currentTime;

    if (!enabled || paused) return;

    while (st.nextIdx < comments.length) {
      const c = comments[st.nextIdx];
      if (c.time > currentTime + 0.3) break;
      if (c.time >= currentTime - 1.0 && st.active.length < 40) {
        let bestLane = 0;
        for (let i = 1; i < 6; i++) {
          if (st.laneFreeAt[i] < st.laneFreeAt[bestLane]) bestLane = i;
        }
        if (st.laneFreeAt[bestLane] <= currentTime + 0.4) {
          const width = canvasRef.current?.width || 1280;
          const speed = 150 + Math.min(c.text.length, 32) * 3;
          st.active.push({
            text: c.text,
            color: c.color || "#ffffff",
            x: width + 20,
            lane: bestLane,
            speed,
          });
          st.laneFreeAt[bestLane] = currentTime + (c.text.length * 18 + 80) / speed;
        }
      }
      st.nextIdx++;
    }
  }, [currentTime, comments, enabled, paused]);

  useEffect(() => {
    if (!enabled) return;
    let rafId = 0;
    let prev = performance.now();

    const draw = (now: number) => {
      const dt = Math.min(0.1, (now - prev) / 1000);
      prev = now;
      const canvas = canvasRef.current;
      if (canvas) {
        const ctx = canvas.getContext("2d");
        if (ctx) {
          ctx.clearRect(0, 0, canvas.width, canvas.height);
          ctx.font = "bold 20px sans-serif";
          ctx.lineWidth = 3;
          ctx.strokeStyle = "rgba(0,0,0,0.75)";
          const nextActive: ActiveTrackItem[] = [];
          for (const item of stateRef.current.active) {
            if (!paused) {
              item.x -= item.speed * dt;
            }
            if (item.x > -700) {
              const y = 34 + item.lane * 34;
              ctx.strokeText(item.text, item.x, y);
              ctx.fillStyle = item.color;
              ctx.fillText(item.text, item.x, y);
              nextActive.push(item);
            }
          }
          stateRef.current.active = nextActive;
        }
      }
      rafId = requestAnimationFrame(draw);
    };
    rafId = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(rafId);
  }, [enabled, paused]);

  if (!enabled) return null;
  return (
    <canvas
      ref={canvasRef}
      width={1280}
      height={720}
      className="pointer-events-none absolute inset-0 h-full w-full"
    />
  );
}
