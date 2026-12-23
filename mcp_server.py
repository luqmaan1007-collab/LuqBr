from mcp.server.fastmcp import FastMCP
import agent

mcp = FastMCP("appsmith")
mcp.tool()(agent.build)
mcp.tool()(agent.cloud_build)
mcp.tool()(agent.cloud_status)
mcp.run()
