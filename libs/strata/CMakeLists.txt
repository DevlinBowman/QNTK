# Build the native library independently of its optional LuaJIT authoring frontend.
cmake_minimum_required(VERSION 3.16)
project(strata LANGUAGES C CXX)
# An empty single-configuration build otherwise runs the interpreter without optimization.
if(NOT CMAKE_CONFIGURATION_TYPES AND NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Strata build configuration" FORCE)
endif()
add_library(strata SHARED
    src/runtime/history/retire.cpp
    src/api/paths.cpp src/catalog/paths.cpp src/catalog/paths/cycles.cpp src/catalog/paths/consequences.cpp
    src/api/retention.cpp src/catalog/history/plan.cpp src/catalog/history/measure.cpp src/runtime/history/measure.cpp
    src/catalog/grouping.cpp src/runtime/grouping.cpp
    src/api/search.cpp src/api/recent.cpp src/api/routes.cpp src/catalog/ability.cpp src/catalog/admit.cpp src/catalog/compile.cpp
    src/catalog/takeback.cpp src/catalog/blocks.cpp src/catalog/instructions.cpp src/runtime/step.cpp src/runtime/publication.cpp src/runtime/context.cpp
    src/runtime/pending.cpp src/runtime/work_links.cpp src/runtime/work.cpp src/runtime/work_history.cpp src/runtime/state.cpp src/runtime/collections.cpp
    src/runtime/collections/store.cpp src/runtime/collections/lifetime.cpp src/runtime/selection.cpp
    src/runtime/storage/membership.cpp src/runtime/storage/edits.cpp src/runtime/storage/history.cpp src/runtime/transaction.cpp src/runtime/takeback.cpp src/runtime/replay.cpp src/runtime/history.cpp src/runtime/events.cpp src/runtime/evaluate.cpp src/runtime/execute.cpp
    src/session/checkpoint.cpp src/session/transfer.cpp src/api/interaction.cpp src/api/query.cpp src/api/decisions.cpp src/api/catalog.cpp src/api/session.cpp src/api/records.cpp src/api/takeback.cpp)
target_include_directories(strata PUBLIC include PRIVATE src)
target_compile_features(strata PRIVATE cxx_std_17)
set_target_properties(strata PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS YES)
if(NOT MSVC)
    target_compile_options(strata PRIVATE -Wall -Wextra -Wpedantic)
endif()

# Keep the public header beside the LuaJIT bindings that load its C declarations.
install(TARGETS strata LIBRARY DESTINATION lib RUNTIME DESTINATION lib ARCHIVE DESTINATION lib)
install(FILES include/strata.h DESTINATION include)
install(DIRECTORY lua DESTINATION . FILES_MATCHING PATTERN "*.lua")

include(CTest)
if(BUILD_TESTING)
    foreach(test IN ITEMS contract catalog host admission paths)
        add_executable(c_${test} tests/${test}.c)
        target_link_libraries(c_${test} PRIVATE strata)
        add_test(NAME c_${test} COMMAND c_${test})
    endforeach()
    add_executable(compiler_contract tests/compiler.cpp)
    target_compile_features(compiler_contract PRIVATE cxx_std_17)
    target_link_libraries(compiler_contract PRIVATE strata)
    add_test(NAME compiler_contract COMMAND compiler_contract)
    set_tests_properties(compiler_contract PROPERTIES LABELS adequacy)
    # Link the engine objects directly so allocation faults stay inside this test process.
    add_executable(allocation_contract tests/allocation.cpp $<TARGET_OBJECTS:strata>)
    target_compile_features(allocation_contract PRIVATE cxx_std_17)
    target_include_directories(allocation_contract PRIVATE include src)
    add_test(NAME allocation_contract COMMAND allocation_contract)
    set_tests_properties(allocation_contract PROPERTIES LABELS adequacy)
    add_executable(checkpoint_contract tests/checkpoint.cpp)
    target_compile_features(checkpoint_contract PRIVATE cxx_std_17)
    target_include_directories(checkpoint_contract PRIVATE src)
    target_link_libraries(checkpoint_contract PRIVATE strata)
    add_test(NAME checkpoint_contract COMMAND checkpoint_contract)
    add_test(NAME inconsistent_checkpoints COMMAND checkpoint_contract --inconsistent)
    set_tests_properties(c_host c_admission c_paths checkpoint_contract inconsistent_checkpoints PROPERTIES LABELS adequacy)
    find_program(LUAJIT luajit)
    if(LUAJIT)
        file(GLOB_RECURSE features RELATIVE ${PROJECT_SOURCE_DIR} CONFIGURE_DEPENDS tests/features/*.lua)
        set(examples ../../examples/strata)
        if(IS_DIRECTORY "${PROJECT_SOURCE_DIR}/${examples}")
            list(APPEND features tests/behavior.lua tests/exchange.lua
                ${examples}/encounter/play.lua ${examples}/stones/play.lua)
            add_test(NAME explore_stones
                COMMAND ${LUAJIT} tools/verify.lua $<TARGET_FILE:strata> tests/support/exploration/game.lua
                    --explore tests/support/exploration/model.lua
                WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
        else()
            # Standalone source distributions omit the checkout's playable rulebooks.
            list(REMOVE_ITEM features
                tests/features/authoring/actions/rulebook.lua
                tests/features/authoring/analysis/stones.lua
                tests/features/authoring/catalog/symbols.lua
                tests/features/authoring/content/prose.lua
                tests/features/authoring/content/verification.lua
                tests/features/intervention/permissions/arbitration.lua
                tests/features/intervention/permissions/passage.lua
                tests/features/player/decisions/decisions.lua
                tests/features/space/grid/inventory.lua
                tests/features/targets/assignment/target_plan.lua)
        endif()
        foreach(test IN ITEMS ${features} tests/admission.lua)
            add_test(NAME ${test} COMMAND ${LUAJIT} ${test} $<TARGET_FILE:strata>)
            set_tests_properties(${test} PROPERTIES WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
            if(test MATCHES "^tests/features/(.*/)?contract_[^/]+[.]lua$")
                set_tests_properties(${test} PROPERTIES LABELS adequacy)
            endif()
        endforeach()
        foreach(mode IN ITEMS count index)
            add_test(NAME retention_${mode}
                COMMAND ${LUAJIT} tools/audit/retention.lua $<TARGET_FILE:strata> ${mode} --check
                WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
        endforeach()
        add_test(NAME ownership_groups
            COMMAND ${LUAJIT} tools/audit/ownership_groups.lua $<TARGET_FILE:strata> --check
            WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
        find_package(Python3 3.7 QUIET COMPONENTS Interpreter)
        if(Python3_Interpreter_FOUND)
            add_test(NAME extension_ledger
                COMMAND ${Python3_EXECUTABLE} -B tools/audit/extensions.py
                WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
            add_test(NAME ownership_inventory
                COMMAND ${Python3_EXECUTABLE} -B tools/audit/ownership.py
                WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
            add_test(NAME contract_mutations
                COMMAND ${Python3_EXECUTABLE} -B tools/audit/adequacy/run.py $<TARGET_FILE:strata> --lua ${LUAJIT}
                WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
            set_tests_properties(contract_mutations PROPERTIES LABELS adequacy)
        else()
            message(STATUS "Python unavailable, skipping the mutation audit")
        endif()
    endif()
endif()
