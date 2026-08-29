import { useState } from "react";

export function useLocalStorageState<T extends boolean | string>(key: string, initial: T) {
  const [value, setValue] = useState<T>(() => {
    const stored = localStorage.getItem(key);
    if (stored === null) return initial;
    return (typeof initial === "boolean" ? stored === "true" : stored) as T;
  });

  const update = (next: T) => {
    setValue(next);
    localStorage.setItem(key, String(next));
  };

  return [value, update] as const;
}
