import { QueryClient } from "@tanstack/react-query";
import { createRouter } from "@tanstack/react-router";
import { routeTree } from "./routeTree.gen";
import { installChunkRecovery } from "./lib/chunk-recovery";

export const getRouter = () => {
  // One client per request: a module-level QueryClient leaks cached data between SSR requests.
  installChunkRecovery();
  const queryClient = new QueryClient();

  const router = createRouter({
    routeTree,
    context: { queryClient },
    scrollRestoration: true,
    // Lets Query own freshness; set caching defaults on the QueryClient, not the router.
    defaultPreloadStaleTime: 0,
    // Fetch a screen's code as soon as a finger or pointer touches its link.
    defaultPreload: "intent",
    defaultPreloadDelay: 0,
  });

  return router;
};
