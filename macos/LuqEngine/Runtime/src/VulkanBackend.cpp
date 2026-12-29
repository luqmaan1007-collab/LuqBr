#include "luq/Backend.hpp"
#include <vulkan/vulkan.h>
#include <fstream>
#include <vector>
#include <unordered_map>
#include <cstring>
namespace luq {
namespace {
struct Particle { float p[4],old[4],n[4]; };
struct Params { std::uint32_t count; float dt,damping,gravity,wind; };
struct Buffer { VkBuffer buffer{}; VkDeviceMemory memory{}; VkDeviceSize size{}; };
class VulkanBackend final:public GraphicsBackend {
 VkInstance instance{}; VkPhysicalDevice physical{}; VkDevice device{}; VkQueue queue{}; std::uint32_t family{};
 VkCommandPool pool{}; VkDescriptorSetLayout descriptorLayout{}; VkPipelineLayout pipelineLayout{}; VkPipeline pipeline{};
 std::unordered_map<std::uint64_t,Buffer> buffers; std::uint64_t next{1};
 void cleanup(){if(device){vkDeviceWaitIdle(device);for(auto&x:buffers){vkDestroyBuffer(device,x.second.buffer,nullptr);vkFreeMemory(device,x.second.memory,nullptr);}buffers.clear();if(pipeline)vkDestroyPipeline(device,pipeline,nullptr);if(pipelineLayout)vkDestroyPipelineLayout(device,pipelineLayout,nullptr);if(descriptorLayout)vkDestroyDescriptorSetLayout(device,descriptorLayout,nullptr);if(pool)vkDestroyCommandPool(device,pool,nullptr);vkDestroyDevice(device,nullptr);}if(instance)vkDestroyInstance(instance,nullptr);}
 bool submit(VkCommandBuffer cmd){VkSubmitInfo si{VK_STRUCTURE_TYPE_SUBMIT_INFO};si.commandBufferCount=1;si.pCommandBuffers=&cmd;return vkQueueSubmit(queue,1,&si,VK_NULL_HANDLE)==VK_SUCCESS&&vkQueueWaitIdle(queue)==VK_SUCCESS;}
public:
 ~VulkanBackend()override{cleanup();}
 const char* backendName()const noexcept override{return "Vulkan";}
 RenderCapabilities capabilities()const noexcept override{return {true,true,true,16384};}
 GraphicsAPI api()const noexcept override{return GraphicsAPI::Vulkan;}
 BackendInfo info()const noexcept override{return {api(),"Vulkan",device!=VK_NULL_HANDLE,pipeline!=VK_NULL_HANDLE,false};}
 bool initialize()override{
  VkApplicationInfo app{VK_STRUCTURE_TYPE_APPLICATION_INFO};app.pApplicationName="LuqEngine";app.apiVersion=VK_API_VERSION_1_1;
  VkInstanceCreateInfo ii{VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};ii.pApplicationInfo=&app;if(vkCreateInstance(&ii,nullptr,&instance)!=VK_SUCCESS)return false;
  std::uint32_t n=0;vkEnumeratePhysicalDevices(instance,&n,nullptr);if(!n)return false;std::vector<VkPhysicalDevice> ps(n);vkEnumeratePhysicalDevices(instance,&n,ps.data());
  for(auto p:ps){std::uint32_t qn=0;vkGetPhysicalDeviceQueueFamilyProperties(p,&qn,nullptr);std::vector<VkQueueFamilyProperties> q(qn);vkGetPhysicalDeviceQueueFamilyProperties(p,&qn,q.data());for(std::uint32_t j=0;j<qn;j++)if(q[j].queueFlags&VK_QUEUE_COMPUTE_BIT){physical=p;family=j;break;}if(physical)break;}if(!physical)return false;
  float priority=1;VkDeviceQueueCreateInfo qi{VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO};qi.queueFamilyIndex=family;qi.queueCount=1;qi.pQueuePriorities=&priority;
  VkDeviceCreateInfo di{VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO};di.queueCreateInfoCount=1;di.pQueueCreateInfos=&qi;if(vkCreateDevice(physical,&di,nullptr,&device)!=VK_SUCCESS)return false;vkGetDeviceQueue(device,family,0,&queue);
  VkCommandPoolCreateInfo pi{VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO};pi.queueFamilyIndex=family;pi.flags=VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT;if(vkCreateCommandPool(device,&pi,nullptr,&pool)!=VK_SUCCESS)return false;
  VkDescriptorSetLayoutBinding bind{};bind.binding=0;bind.descriptorType=VK_DESCRIPTOR_TYPE_STORAGE_BUFFER;bind.descriptorCount=1;bind.stageFlags=VK_SHADER_STAGE_COMPUTE_BIT;
  VkDescriptorSetLayoutCreateInfo li{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO};li.bindingCount=1;li.pBindings=&bind;if(vkCreateDescriptorSetLayout(device,&li,nullptr,&descriptorLayout)!=VK_SUCCESS)return false;
  VkPushConstantRange range{};range.stageFlags=VK_SHADER_STAGE_COMPUTE_BIT;range.size=sizeof(Params);
  VkPipelineLayoutCreateInfo pli{VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO};pli.setLayoutCount=1;pli.pSetLayouts=&descriptorLayout;pli.pushConstantRangeCount=1;pli.pPushConstantRanges=&range;if(vkCreatePipelineLayout(device,&pli,nullptr,&pipelineLayout)!=VK_SUCCESS)return false;
  std::ifstream f(LUQ_VULKAN_CLOTH_SPV,std::ios::binary|std::ios::ate);if(!f)return false;auto len=f.tellg();if(len<=0)return false;std::vector<std::uint32_t> code(std::size_t(len)/4);f.seekg(0);f.read(reinterpret_cast<char*>(code.data()),len);
  VkShaderModuleCreateInfo sm{VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO};sm.codeSize=code.size()*4;sm.pCode=code.data();VkShaderModule module{};if(vkCreateShaderModule(device,&sm,nullptr,&module)!=VK_SUCCESS)return false;
  VkPipelineShaderStageCreateInfo stage{VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO};stage.stage=VK_SHADER_STAGE_COMPUTE_BIT;stage.module=module;stage.pName="main";
  VkComputePipelineCreateInfo cp{VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO};cp.stage=stage;cp.layout=pipelineLayout;auto result=vkCreateComputePipelines(device,VK_NULL_HANDLE,1,&cp,nullptr,&pipeline);vkDestroyShaderModule(device,module,nullptr);return result==VK_SUCCESS;
 }
 void beginFrame()override{} void endFrame()override{}
 BufferHandle createBuffer(std::size_t bytes,bool)override{
  if(!device||!bytes)return{};Buffer b{};b.size=bytes;VkBufferCreateInfo bi{VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO};bi.size=bytes;bi.usage=VK_BUFFER_USAGE_STORAGE_BUFFER_BIT|VK_BUFFER_USAGE_TRANSFER_SRC_BIT|VK_BUFFER_USAGE_TRANSFER_DST_BIT;bi.sharingMode=VK_SHARING_MODE_EXCLUSIVE;
  if(vkCreateBuffer(device,&bi,nullptr,&b.buffer)!=VK_SUCCESS)return{};VkMemoryRequirements req{};vkGetBufferMemoryRequirements(device,b.buffer,&req);VkPhysicalDeviceMemoryProperties mp{};vkGetPhysicalDeviceMemoryProperties(physical,&mp);std::uint32_t mt=UINT32_MAX;
  for(std::uint32_t i=0;i<mp.memoryTypeCount;i++)if((req.memoryTypeBits&(1u<<i))&&(mp.memoryTypes[i].propertyFlags&VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT)&&(mp.memoryTypes[i].propertyFlags&VK_MEMORY_PROPERTY_HOST_COHERENT_BIT)){mt=i;break;}
  if(mt==UINT32_MAX){vkDestroyBuffer(device,b.buffer,nullptr);return{};}VkMemoryAllocateInfo ai{VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO};ai.allocationSize=req.size;ai.memoryTypeIndex=mt;
  if(vkAllocateMemory(device,&ai,nullptr,&b.memory)!=VK_SUCCESS||vkBindBufferMemory(device,b.buffer,b.memory,0)!=VK_SUCCESS){if(b.memory)vkFreeMemory(device,b.memory,nullptr);vkDestroyBuffer(device,b.buffer,nullptr);return{};}
  auto id=next++;buffers.emplace(id,b);return{id};
 }
 void destroyBuffer(BufferHandle h)noexcept override{auto i=buffers.find(h.value);if(i==buffers.end())return;vkDestroyBuffer(device,i->second.buffer,nullptr);vkFreeMemory(device,i->second.memory,nullptr);buffers.erase(i);}
 bool upload(BufferHandle h,const void*d,std::size_t n,std::size_t o)override{return copy(h,const_cast<void*>(d),n,o,false);}
 bool readback(BufferHandle h,void*d,std::size_t n,std::size_t o)override{return copy(h,d,n,o,true);}
 bool dispatchClothIntegration(BufferHandle h,std::uint32_t count,float dt,float damping,float gravity,float wind)override{
  auto it=buffers.find(h.value);if(it==buffers.end()||!pipeline||!count||it->second.size<count*sizeof(Particle))return false;
  VkDescriptorPoolSize ps{VK_DESCRIPTOR_TYPE_STORAGE_BUFFER,1};VkDescriptorPoolCreateInfo dpi{VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO};dpi.maxSets=1;dpi.poolSizeCount=1;dpi.pPoolSizes=&ps;VkDescriptorPool dp{};if(vkCreateDescriptorPool(device,&dpi,nullptr,&dp)!=VK_SUCCESS)return false;
  VkDescriptorSetAllocateInfo dai{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO};dai.descriptorPool=dp;dai.descriptorSetCount=1;dai.pSetLayouts=&descriptorLayout;VkDescriptorSet set{};if(vkAllocateDescriptorSets(device,&dai,&set)!=VK_SUCCESS){vkDestroyDescriptorPool(device,dp,nullptr);return false;}
  VkDescriptorBufferInfo db{it->second.buffer,0,it->second.size};VkWriteDescriptorSet wr{VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET};wr.dstSet=set;wr.dstBinding=0;wr.descriptorCount=1;wr.descriptorType=VK_DESCRIPTOR_TYPE_STORAGE_BUFFER;wr.pBufferInfo=&db;vkUpdateDescriptorSets(device,1,&wr,0,nullptr);
  VkCommandBuffer cmd{};VkCommandBufferAllocateInfo cai{VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO};cai.commandPool=pool;cai.level=VK_COMMAND_BUFFER_LEVEL_PRIMARY;cai.commandBufferCount=1;if(vkAllocateCommandBuffers(device,&cai,&cmd)!=VK_SUCCESS){vkDestroyDescriptorPool(device,dp,nullptr);return false;}
  VkCommandBufferBeginInfo begin{VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO};begin.flags=VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT;bool ok=vkBeginCommandBuffer(cmd,&begin)==VK_SUCCESS;
  if(ok){Params p{count,dt,damping,gravity,wind};vkCmdBindPipeline(cmd,VK_PIPELINE_BIND_POINT_COMPUTE,pipeline);vkCmdBindDescriptorSets(cmd,VK_PIPELINE_BIND_POINT_COMPUTE,pipelineLayout,0,1,&set,0,nullptr);vkCmdPushConstants(cmd,pipelineLayout,VK_SHADER_STAGE_COMPUTE_BIT,0,sizeof(p),&p);vkCmdDispatch(cmd,(count+127)/128,1,1);ok=vkEndCommandBuffer(cmd)==VK_SUCCESS;}
  if(ok)ok=submit(cmd);vkFreeCommandBuffers(device,pool,1,&cmd);vkDestroyDescriptorPool(device,dp,nullptr);return ok;
 }
private:
 bool copy(BufferHandle h,void*d,std::size_t n,std::size_t o,bool read){auto i=buffers.find(h.value);if(i==buffers.end()||!d||o+n>i->second.size)return false;void*p=nullptr;if(vkMapMemory(device,i->second.memory,0,i->second.size,0,&p)!=VK_SUCCESS)return false;if(read)std::memcpy(d,(char*)p+o,n);else std::memcpy((char*)p+o,d,n);vkUnmapMemory(device,i->second.memory);return true;}
};
}
std::unique_ptr<GraphicsBackend> createVulkanBackend(){return std::make_unique<VulkanBackend>();}
}
