import {createRootRoute,createRoute,Outlet} from "@tanstack/react-router"
import {StudioPage} from "./routes/studio"
const rootRoute=createRootRoute({component:()=> <Outlet/>})
const studioRoute=createRoute({getParentRoute:()=>rootRoute,path:"/",component:StudioPage})
export const routeTree=rootRoute.addChildren([studioRoute])