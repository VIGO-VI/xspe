# SPDX-License-Identifier: GPL-3.0-or-later
# vkdynamic.cmake: the run-time half of vklimits.h for XSPE_VK_LIMITS=dynamic (docs/build-models.md, "GPU").
# Included by cmake/vkdevice.cmake (MODE=dynamic) with its variables: limits, features, struct_<n>,
# member_<n>, type_<n>, count_<n>, kind_<n>, floor_<n>, floor_applies_<n>, cpre, h.
#
# Appends to H:
#   struct <prefix>_vk_rt_s   one field per limit (its Lisp name, '-' as '_') and per feature
#                             (feature_<name>), and extension_<name> for the extensions below
#   <prefix>_vk_rt            the struct, static: vklimits.h is included by the presenter only
#   <PREFIX>_VK_<LIMIT>, <PREFIX>_VK_FEATURE_<F>, <PREFIX>_VK_EXTENSION_<E>
#                             the baked build's names, as reads of the struct
#   <prefix>_vk_rt_fill(pd, ext, n)
#                             fills it from the device (vkGetPhysicalDeviceFeatures2 and
#                             Properties2 with the structs the device's version and extensions
#                             have), checks every value against the spec's requirement at API
#                             (the floor the Lisp planned for) and returns -1, each shortfall said,
#                             for a device below it
#   <PREFIX>_VK_RT_NFEATURES, <prefix>_vk_rt_feature_off[]
#                             feature I's place in the struct, I in src/isa/vk/gen/limits.lisp's
#                             order (VK-FEATURE-RT, host-vk-feature)

string(TOLOWER "${cpre}" lpre)
set(rt "${lpre}rt")

# the extensions the build's code asks the struct about: those of the structs the limits and features
# come from, and the presenter's (tools/ctil/resolute/vulkan/present.c, known_extensions)
set(rt_extensions VK_EXT_depth_clip_enable VK_EXT_provoking_vertex VK_EXT_color_write_enable
    VK_KHR_line_rasterization VK_EXT_line_rasterization VK_KHR_push_descriptor VK_EXT_custom_border_color
    VK_EXT_depth_clip_control VK_EXT_depth_range_unrestricted VK_KHR_dynamic_rendering_local_read
    VK_KHR_shader_fma)

# a struct of the limits and features -> its C variable, its guard (the extension's name, or a core
# version's macro), and its sType
function(rt_struct_info struct)
    set(ext "")
    set(guard "")
    if(struct STREQUAL "VkPhysicalDeviceLimits")
        set(var "p2.properties.limits")
    elseif(struct STREQUAL "VkPhysicalDeviceFeatures")
        set(var "f2.features")
    else()
        string(REGEX REPLACE "^VkPhysicalDevice" "" b "${struct}")
        set(var "s_${b}")
        if(b MATCHES "^Vulkan([0-9])([0-9])(Features|Properties)$")
            set(guard "VK_VERSION_${CMAKE_MATCH_1}_${CMAKE_MATCH_2}")
            string(TOUPPER "${CMAKE_MATCH_3}" kind)
            set(stype "VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_${CMAKE_MATCH_1}_${CMAKE_MATCH_2}_${kind}")
        elseif(b MATCHES "^(.*)(Features|Properties)(EXT|KHR)$")
            # VkPhysicalDeviceCustomBorderColorFeaturesEXT -> VK_EXT_custom_border_color
            string(REGEX REPLACE "([a-z0-9])([A-Z])" "\\1_\\2" snake "${CMAKE_MATCH_1}")
            string(TOLOWER "${snake}" snake)
            set(ext "VK_${CMAKE_MATCH_3}_${snake}")
            set(guard "${ext}")
            string(REGEX REPLACE "([a-z0-9])([A-Z])" "\\1_\\2" st "PhysicalDevice${b}")
            string(TOUPPER "${st}" st)
            set(stype "VK_STRUCTURE_TYPE_${st}")
        else()
            message(FATAL_ERROR "vkdynamic.cmake: no rule for the struct ${struct}")
        endif()
        set(rt_stype_${struct} "${stype}" PARENT_SCOPE)
    endif()
    set(rt_var_${struct} "${var}" PARENT_SCOPE)
    set(rt_ext_${struct} "${ext}" PARENT_SCOPE)
    set(rt_guard_${struct} "${guard}" PARENT_SCOPE)
endfunction()

function(rt_field out n)
    string(REPLACE "-" "_" f "${n}")
    set(${out} "${f}" PARENT_SCOPE)
endfunction()

set(structs)
foreach(n ${limits} ${features})
    if(NOT struct_${n} IN_LIST structs)
        list(APPEND structs ${struct_${n}})
        rt_struct_info(${struct_${n}})
        if(NOT rt_ext_${struct_${n}} STREQUAL "" AND NOT rt_ext_${struct_${n}} IN_LIST rt_extensions)
            list(APPEND rt_extensions ${rt_ext_${struct_${n}}})
        endif()
    endif()
endforeach()

# ---- the struct and the names ----
string(APPEND h "
/* ---- dynamic: the run's device (cmake/vkdynamic.cmake) ---- */
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <vulkan/vulkan.h>
static struct ${rt}_s {
")
set(names "")
foreach(n ${limits})
    rt_field(f ${n})
    set(t "${type_${n}}")
    if(t MATCHES "Flags$")
        set(t uint32_t)
    endif()
    string(TOUPPER "${n}" cn)
    string(REPLACE "-" "_" cn "${cn}")
    if(count_${n} GREATER 1)
        string(APPEND h "\t${t} ${f}[${count_${n}}];\n")
        math(EXPR last "${count_${n}} - 1")
        foreach(i RANGE ${last})
            string(APPEND names "#define ${cpre}${cn}_${i} (${rt}.${f}[${i}])\n")
        endforeach()
    else()
        string(APPEND h "\t${t} ${f};\n")
        string(APPEND names "#define ${cpre}${cn} (${rt}.${f})\n")
    endif()
endforeach()
foreach(n ${features})
    rt_field(f ${n})
    string(APPEND h "\tVkBool32 feature_${f};\n")
    string(TOUPPER "${n}" cn)
    string(REPLACE "-" "_" cn "${cn}")
    string(APPEND names "#define ${cpre}FEATURE_${cn} (${rt}.feature_${f})\n")
endforeach()
foreach(e ${rt_extensions})
    string(REGEX REPLACE "^VK_" "" ce "${e}")
    string(TOLOWER "${ce}" le)
    string(TOUPPER "${ce}" ue)
    string(APPEND h "\tVkBool32 extension_${le};\n")
    string(APPEND names "#define ${cpre}EXTENSION_${ue} (${rt}.extension_${le})\n")
endforeach()
string(APPEND h "} ${rt};\n${names}")

# feature I's place, for the Lisp's run-time reads (VK-FEATURE-RT)
list(LENGTH features nf)
string(APPEND h "#define ${cpre}RT_NFEATURES ${nf}u\nstatic const unsigned short ${rt}_feature_off[${nf}] = {\n")
foreach(n ${features})
    rt_field(f ${n})
    string(APPEND h "\toffsetof(struct ${rt}_s, feature_${f}),\n")
endforeach()
string(APPEND h "};\n")
# limit I's place, element size and kind (1: float), for VK-LIMIT-RT
list(LENGTH limits nl)
string(APPEND h "#define ${cpre}RT_NLIMITS ${nl}u\nstatic const struct { unsigned short off, size, count, flt; } ${rt}_limit[${nl}] = {\n")
foreach(n ${limits})
    rt_field(f ${n})
    set(flt 0)
    if(type_${n} STREQUAL "float")
        set(flt 1)
    endif()
    if(count_${n} GREATER 1)
        set(sz "sizeof ${rt}.${f}[0]")
    else()
        set(sz "sizeof ${rt}.${f}")
    endif()
    string(APPEND h "\t{ offsetof(struct ${rt}_s, ${f}), ${sz}, ${count_${n}}, ${flt} },\n")
endforeach()
string(APPEND h "};\n")

# ---- the fill ----
string(APPEND h "
/* ${rt} from physical device PD, whose extensions are EXT[0..N-1]: 0, or -1 (each shortfall said on stderr)
   when the device is below the Vulkan ${API} spec's requirements the build planned for */
static int ${rt}_fill(VkPhysicalDevice pd, const VkExtensionProperties *ext, uint32_t n)
{
\tVkPhysicalDeviceFeatures2 f2;
\tVkPhysicalDeviceProperties2 p2;
\tVkPhysicalDeviceProperties p1;
\tuint32_t i, api;
\tint bad = 0;
")
foreach(st ${structs})
    if(NOT rt_var_${st} MATCHES "^s_")
        continue()
    endif()
    string(APPEND h "#ifdef ${rt_guard_${st}}\n\t${st} ${rt_var_${st}};\n#endif\n")
endforeach()
string(APPEND h "
\tmemset(&${rt}, 0, sizeof ${rt});
\tfor (i = 0; i < n; i++) {
\t\tconst char *e = ext[i].extensionName;
")
foreach(e ${rt_extensions})
    string(REGEX REPLACE "^VK_" "" ce "${e}")
    string(TOLOWER "${ce}" le)
    string(APPEND h "\t\tif (!strcmp(e, \"${e}\"))\n\t\t\t${rt}.extension_${le} = VK_TRUE;\n")
endforeach()
string(APPEND h "\t}
\tvkGetPhysicalDeviceProperties(pd, &p1);
\tapi = p1.apiVersion;
\tif (VK_API_VERSION_MAJOR(api) < ${api_major} ||
\t    (VK_API_VERSION_MAJOR(api) == ${api_major} && VK_API_VERSION_MINOR(api) < ${api_minor})) {
\t\tfprintf(stderr, \"present: %s has Vulkan %u.%u, the build wants ${API} (XSPE_VK_API)\\n\", p1.deviceName,
\t\t\tVK_API_VERSION_MAJOR(api), VK_API_VERSION_MINOR(api));
\t\treturn -1;
\t}
\tmemset(&f2, 0, sizeof f2);
\tf2.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2;
\tmemset(&p2, 0, sizeof p2);
\tp2.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2;
")
# chain each struct the device has: a core version's when the device's version reaches it, an
# extension's when the device has the extension (and the headers know both)
foreach(st ${structs})
    if(NOT rt_var_${st} MATCHES "^s_")
        continue()
    endif()
    set(v ${rt_var_${st}})
    if(st MATCHES "Features")
        set(chain f2)
    else()
        set(chain p2)
    endif()
    if(rt_guard_${st} MATCHES "^VK_VERSION_([0-9])_([0-9])$")
        set(cond "api >= VK_MAKE_API_VERSION(0, ${CMAKE_MATCH_1}, ${CMAKE_MATCH_2}, 0)")
    else()
        string(REGEX REPLACE "^VK_" "" ce "${rt_ext_${st}}")
        string(TOLOWER "${ce}" le)
        set(cond "${rt}.extension_${le}")
    endif()
    string(APPEND h "#ifdef ${rt_guard_${st}}
\tmemset(&${v}, 0, sizeof ${v});
\t${v}.sType = ${rt_stype_${st}};
\tif (${cond}) {
\t\t${v}.pNext = ${chain}.pNext;
\t\t${chain}.pNext = &${v};
\t}
#endif
")
endforeach()
string(APPEND h "\tvkGetPhysicalDeviceFeatures2(pd, &f2);\n\tvkGetPhysicalDeviceProperties2(pd, &p2);\n")
# the copies
foreach(n ${limits} ${features})
    set(st ${struct_${n}})
    set(v ${rt_var_${st}})
    rt_field(f ${n})
    if(n IN_LIST features)
        set(f "feature_${f}")
    endif()
    set(g "")
    if(v MATCHES "^s_")
        set(g "${rt_guard_${st}}")
    endif()
    if(NOT g STREQUAL "")
        string(APPEND h "#ifdef ${g}\n")
    endif()
    if(count_${n} GREATER 1)
        string(APPEND h "\tmemcpy(${rt}.${f}, ${v}.${member_${n}}, sizeof ${rt}.${f});\n")
    else()
        string(APPEND h "\t${rt}.${f} = ${v}.${member_${n}};\n")
    endif()
    if(NOT g STREQUAL "")
        string(APPEND h "#endif\n")
    endif()
endforeach()
# the floor: the spec's requirement at API, as the configure-time check of a device build (vkdevice.cmake's
# check) holds it; a feature the spec requires must be there
string(APPEND h "\t/* the floor the build planned for */\n")
foreach(n ${limits})
    if(NOT floor_applies_${n} OR "${floor_${n}}" STREQUAL "")
        continue()
    endif()
    rt_field(f ${n})
    set(fv "${floor_${n}}")
    set(conds)
    if(kind_${n} STREQUAL ":range")
        list(GET fv 0 lo)
        list(GET fv 1 hi)
        list(APPEND conds "${rt}.${f}[0] > ${lo}" "${rt}.${f}[1] < ${hi}")
    elseif(kind_${n} STREQUAL ":subset")
        list(APPEND conds "(${rt}.${f} & ${fv}u) != ${fv}u")
    else()
        set(i 0)
        foreach(e ${fv})
            if(e STREQUAL "t")
                set(e 1)
            elseif(e STREQUAL "nil")
                set(e 0)
            endif()
            if(count_${n} GREATER 1)
                set(x "${rt}.${f}[${i}]")
            else()
                set(x "${rt}.${f}")
            endif()
            if(kind_${n} STREQUAL ":min" AND NOT e STREQUAL "0")
                list(APPEND conds "${x} < ${e}")
            elseif(kind_${n} STREQUAL ":max")
                list(APPEND conds "${x} > ${e}")
            endif()
            math(EXPR i "${i} + 1")
        endforeach()
    endif()
    # a limit of a struct the device may lack holds only where it has it
    set(st ${struct_${n}})
    set(gate "")
    if(rt_var_${st} MATCHES "^s_")
        if(rt_guard_${st} MATCHES "^VK_VERSION_([0-9])_([0-9])$")
            set(gate "api >= VK_MAKE_API_VERSION(0, ${CMAKE_MATCH_1}, ${CMAKE_MATCH_2}, 0) && ")
        else()
            string(REGEX REPLACE "^VK_" "" ce "${rt_ext_${st}}")
            string(TOLOWER "${ce}" le)
            set(gate "${rt}.extension_${le} && ")
        endif()
    endif()
    foreach(c ${conds})
        string(APPEND h "\tif (${gate}${c}) {\n\t\tfprintf(stderr, \"present: %s: ${member_${n}} (${c}) is below the Vulkan ${API} spec's requirement\\n\", p1.deviceName);\n\t\tbad = 1;\n\t}\n")
    endforeach()
endforeach()
foreach(n ${features})
    if("${floor_${n}}" STREQUAL "t")
        rt_field(f ${n})
        string(APPEND h "\tif (!${rt}.feature_${f}) {\n\t\tfprintf(stderr, \"present: %s has no ${member_${n}}, which the Vulkan ${API} spec requires\\n\", p1.deviceName);\n\t\tbad = 1;\n\t}\n")
    endif()
endforeach()
string(APPEND h "\treturn bad ? -1 : 0;\n}\n")

# ---- the driver table at run time ----
# A device build drops a banned feature, gives a banned limit the spec's requirement and leaves a banned
# extension out at configure time (vkdevice.cmake). A dynamic build does the same to the struct when the
# presenter has read the driver table for the run's driver (vk_bans_apply, bans.h): OFF(key) is 1 for each
# key turned off. A feature the spec requires stays: the plans count on it. Tables, one loop each.
set(fl "")
foreach(n ${limits})
    if(NOT floor_applies_${n} OR "${floor_${n}}" STREQUAL "")
        continue()
    endif()
    rt_field(f ${n})
    set(vals)
    foreach(e ${floor_${n}})
        if(e STREQUAL "t")
            set(e 1)
        elseif(e STREQUAL "nil")
            set(e 0)
        endif()
        list(APPEND vals ${e})
    endforeach()
    list(JOIN vals ", " vt)
    if(count_${n} GREATER 1)
        string(APPEND fl "\t.${f} = { ${vt} },\n")
    else()
        string(APPEND fl "\t.${f} = ${vt},\n")
    endif()
endforeach()
string(APPEND h "
/* the spec's requirement of each limit that has one: what a banned limit takes */
static const struct ${rt}_s ${rt}_floor = {
${fl}};
/* limit I's Vulkan name and whether it has a requirement; feature I's name and whether the spec requires it */
static const struct { const char *name; unsigned char floor; } ${rt}_limit_key[${nl}] = {
")
foreach(n ${limits})
    set(has 1)
    if(NOT floor_applies_${n} OR "${floor_${n}}" STREQUAL "")
        set(has 0)
    endif()
    string(APPEND h "\t{ \"${member_${n}}\", ${has} },\n")
endforeach()
string(APPEND h "};\nstatic const struct { const char *name; unsigned char required; } ${rt}_feature_key[${nf}] = {\n")
foreach(n ${features})
    set(req 0)
    if("${floor_${n}}" STREQUAL "t")
        set(req 1)
    endif()
    string(APPEND h "\t{ \"${member_${n}}\", ${req} },\n")
endforeach()
string(APPEND h "};

/* the keys the driver table (or KIT_VK_OFF) turns off on the run's driver, taken out of ${rt} as a device
   build takes them out at configure time; each said on stderr */
static void ${rt}_bans(int (*off)(const char *))
{
\tunsigned i;
\tfor (i = 0; i < ${cpre}RT_NFEATURES; i++) {
\t\tVkBool32 *b = (VkBool32 *)((char *)&${rt} + ${rt}_feature_off[i]);
\t\tif (*b && !${rt}_feature_key[i].required && off(${rt}_feature_key[i].name)) {
\t\t\t*b = VK_FALSE;
\t\t\tfprintf(stderr, \"present: %s taken as absent (the driver table)\\n\", ${rt}_feature_key[i].name);
\t\t}
\t}
\tfor (i = 0; i < ${cpre}RT_NLIMITS; i++)
\t\tif (${rt}_limit_key[i].floor && off(${rt}_limit_key[i].name)) {
\t\t\tmemcpy((char *)&${rt} + ${rt}_limit[i].off, (const char *)&${rt}_floor + ${rt}_limit[i].off,
\t\t\t       (size_t)${rt}_limit[i].size * ${rt}_limit[i].count);
\t\t\tfprintf(stderr, \"present: %s taken at the spec's requirement (the driver table)\\n\", ${rt}_limit_key[i].name);
\t\t}
")
foreach(e ${rt_extensions})
    string(REGEX REPLACE "^VK_" "" ce "${e}")
    string(TOLOWER "${ce}" le)
    string(APPEND h "\tif (${rt}.extension_${le} && off(\"${e}\"))\n\t\t${rt}.extension_${le} = VK_FALSE;\n")
endforeach()
string(APPEND h "}\n")
