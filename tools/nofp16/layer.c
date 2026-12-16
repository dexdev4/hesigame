// A Vulkan layer that hides 16-bit shader arithmetic and 16-bit storage, so an engine that switches its
// half-precision shading on from those features leaves it off. Set NOFP16_PASS=1 to report the features unchanged.
#include <vulkan/vulkan.h>
#include <vulkan/vk_layer.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

static PFN_vkGetInstanceProcAddr next_gipa;
static PFN_vkGetDeviceProcAddr next_gdpa;
static VkInstance the_instance;

static int masking(void) { const char *e = getenv("NOFP16_PASS"); return !(e && e[0] == '1'); }

static void mask_chain(void *p) {
	VkBaseOutStructure *s = (VkBaseOutStructure *)p;
	for (; s; s = s->pNext) {
		switch (s->sType) {
		case VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_FLOAT16_INT8_FEATURES:
			((VkPhysicalDeviceShaderFloat16Int8Features *)s)->shaderFloat16 = VK_FALSE; break;
		case VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES:
			((VkPhysicalDevice16BitStorageFeatures *)s)->storageBuffer16BitAccess = VK_FALSE;
			((VkPhysicalDevice16BitStorageFeatures *)s)->uniformAndStorageBuffer16BitAccess = VK_FALSE; break;
		case VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES:
			((VkPhysicalDeviceVulkan11Features *)s)->storageBuffer16BitAccess = VK_FALSE;
			((VkPhysicalDeviceVulkan11Features *)s)->uniformAndStorageBuffer16BitAccess = VK_FALSE; break;
		case VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES:
			((VkPhysicalDeviceVulkan12Features *)s)->shaderFloat16 = VK_FALSE; break;
		default: break;
		}
	}
}

static VKAPI_ATTR void VKAPI_CALL nf_GetPhysicalDeviceFeatures(VkPhysicalDevice pd, VkPhysicalDeviceFeatures *f) {
	((PFN_vkGetPhysicalDeviceFeatures)next_gipa(the_instance, "vkGetPhysicalDeviceFeatures"))(pd, f);
	if (masking()) f->shaderInt16 = VK_FALSE;
}
static VKAPI_ATTR void VKAPI_CALL nf_GetPhysicalDeviceFeatures2(VkPhysicalDevice pd, VkPhysicalDeviceFeatures2 *f) {
	((PFN_vkGetPhysicalDeviceFeatures2)next_gipa(the_instance, "vkGetPhysicalDeviceFeatures2"))(pd, f);
	if (masking()) { f->features.shaderInt16 = VK_FALSE; mask_chain(f->pNext); }
}
static VKAPI_ATTR void VKAPI_CALL nf_GetPhysicalDeviceFeatures2KHR(VkPhysicalDevice pd, VkPhysicalDeviceFeatures2 *f) {
	((PFN_vkGetPhysicalDeviceFeatures2)next_gipa(the_instance, "vkGetPhysicalDeviceFeatures2KHR"))(pd, f);
	if (masking()) { f->features.shaderInt16 = VK_FALSE; mask_chain(f->pNext); }
}

static VKAPI_ATTR VkResult VKAPI_CALL nf_CreateInstance(const VkInstanceCreateInfo *ci, const VkAllocationCallbacks *a, VkInstance *inst) {
	VkLayerInstanceCreateInfo *chain = (VkLayerInstanceCreateInfo *)ci->pNext;
	while (chain && !(chain->sType == VK_STRUCTURE_TYPE_LOADER_INSTANCE_CREATE_INFO && chain->function == VK_LAYER_LINK_INFO))
		chain = (VkLayerInstanceCreateInfo *)chain->pNext;
	if (!chain) return VK_ERROR_INITIALIZATION_FAILED;
	next_gipa = chain->u.pLayerInfo->pfnNextGetInstanceProcAddr;
	chain->u.pLayerInfo = chain->u.pLayerInfo->pNext;
	PFN_vkCreateInstance create = (PFN_vkCreateInstance)next_gipa(VK_NULL_HANDLE, "vkCreateInstance");
	VkResult r = create(ci, a, inst);
	if (r == VK_SUCCESS) the_instance = *inst;
	fprintf(stderr, "[nofp16] instance created, masking=%d\n", masking());
	return r;
}

static VKAPI_ATTR VkResult VKAPI_CALL nf_CreateDevice(VkPhysicalDevice pd, const VkDeviceCreateInfo *ci, const VkAllocationCallbacks *a, VkDevice *dev) {
	VkLayerDeviceCreateInfo *chain = (VkLayerDeviceCreateInfo *)ci->pNext;
	while (chain && !(chain->sType == VK_STRUCTURE_TYPE_LOADER_DEVICE_CREATE_INFO && chain->function == VK_LAYER_LINK_INFO))
		chain = (VkLayerDeviceCreateInfo *)chain->pNext;
	if (!chain) return VK_ERROR_INITIALIZATION_FAILED;
	PFN_vkGetInstanceProcAddr gipa = chain->u.pLayerInfo->pfnNextGetInstanceProcAddr;
	next_gdpa = chain->u.pLayerInfo->pfnNextGetDeviceProcAddr;
	chain->u.pLayerInfo = chain->u.pLayerInfo->pNext;
	PFN_vkCreateDevice create = (PFN_vkCreateDevice)gipa(the_instance, "vkCreateDevice");
	// Report what the application switched on.
	int f16 = 0, i16 = ci->pEnabledFeatures ? ci->pEnabledFeatures->shaderInt16 : 0, s16 = 0;
	for (const VkBaseInStructure *s = ci->pNext; s; s = s->pNext) {
		if (s->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2) i16 |= ((const VkPhysicalDeviceFeatures2 *)s)->features.shaderInt16;
		if (s->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_FLOAT16_INT8_FEATURES) f16 |= ((const VkPhysicalDeviceShaderFloat16Int8Features *)s)->shaderFloat16;
		if (s->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES) f16 |= ((const VkPhysicalDeviceVulkan12Features *)s)->shaderFloat16;
		if (s->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES) s16 |= ((const VkPhysicalDevice16BitStorageFeatures *)s)->storageBuffer16BitAccess;
		if (s->sType == VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES) s16 |= ((const VkPhysicalDeviceVulkan11Features *)s)->storageBuffer16BitAccess;
	}
	fprintf(stderr, "[nofp16] device enables shaderFloat16=%d shaderInt16=%d storageBuffer16BitAccess=%d\n", f16, i16, s16);
	return create(pd, ci, a, dev);
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL nf_GetDeviceProcAddr(VkDevice dev, const char *name) {
	if (!strcmp(name, "vkGetDeviceProcAddr")) return (PFN_vkVoidFunction)nf_GetDeviceProcAddr;
	return next_gdpa(dev, name);
}

VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL nf_GetInstanceProcAddr(VkInstance inst, const char *name) {
	if (!strcmp(name, "vkGetInstanceProcAddr")) return (PFN_vkVoidFunction)nf_GetInstanceProcAddr;
	if (!strcmp(name, "vkCreateInstance")) return (PFN_vkVoidFunction)nf_CreateInstance;
	if (!strcmp(name, "vkCreateDevice")) return (PFN_vkVoidFunction)nf_CreateDevice;
	if (!strcmp(name, "vkGetDeviceProcAddr")) return (PFN_vkVoidFunction)nf_GetDeviceProcAddr;
	if (!strcmp(name, "vkGetPhysicalDeviceFeatures")) return (PFN_vkVoidFunction)nf_GetPhysicalDeviceFeatures;
	if (!strcmp(name, "vkGetPhysicalDeviceFeatures2")) return (PFN_vkVoidFunction)nf_GetPhysicalDeviceFeatures2;
	if (!strcmp(name, "vkGetPhysicalDeviceFeatures2KHR")) return (PFN_vkVoidFunction)nf_GetPhysicalDeviceFeatures2KHR;
	return next_gipa ? next_gipa(inst, name) : NULL;
}

VKAPI_ATTR VkResult VKAPI_CALL nf_NegotiateLoaderLayerInterfaceVersion(VkNegotiateLayerInterface *v) {
	if (v->loaderLayerInterfaceVersion > 2) v->loaderLayerInterfaceVersion = 2;
	v->pfnGetInstanceProcAddr = nf_GetInstanceProcAddr;
	v->pfnGetDeviceProcAddr = nf_GetDeviceProcAddr;
	v->pfnGetPhysicalDeviceProcAddr = NULL;
	return VK_SUCCESS;
}
