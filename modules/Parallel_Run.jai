//
// Run child processes in parallel, at most max_parallel at a time.
//
parallel_run :: (args_for_each_run: [][]string, max_parallel: s32) -> bool {
  assert(max_parallel > 0, "parallel_run: max_parallel must be positive, got %", max_parallel);

  fail :: (fmt: string, args: ..Any) #expand {
    for * children if it.started && !it.done {
      kill_process(*it.proc);
    }
    log_error(fmt, ..args);
    return,invoker false;
  }

  children: [..]struct { proc: Process; started: bool; done: bool; };
  array_resize(*children, args_for_each_run.count);
  defer {
      for * children if it.started deinit(*it.proc);
  }

  next_to_start := 0;
  running_count := 0;
  done_count := 0;
  while done_count < children.count {
    // spawn processes while we have free slots
    while running_count < max_parallel && next_to_start < children.count {
      child := *children[next_to_start];
      if !create_process(*child.proc, ..args_for_each_run[next_to_start], capture_and_return_output=true)
        fail("Failed to create subprocess for build %", next_to_start);
      child.started = true;
      next_to_start += 1;
      running_count += 1;
    }

    // interleave output
    made_progress := false;
    for * children {
      if !it.started || it.done continue;
      child := *it.proc;

      out_buf: [4096]u8;
      err_buf: [4096]u8;
      read_ok, output_bytes, error_bytes := read_from_process(child, out_buf, err_buf, timeout_ms = 0);
      if !read_ok fail("Failed while reading output from build %", it_index);

      if output_bytes > 0 {
        write_string(to_string(out_buf.data, output_bytes), to_standard_error = false);
        made_progress = true;
      }
      if error_bytes > 0 {
        write_string(to_string(err_buf.data, error_bytes), to_standard_error = true);
        made_progress = true;
      }

      if child.output.eof && child.error.eof {
        result_ok, process_result := get_process_result(child, timeout_ms = -1);
        if !result_ok fail("Failed to fetch subprocess result for build %", it_index);

        it.done = true;
        done_count += 1;
        running_count -= 1;
        made_progress = true;

        if process_result.type != .EXITED || process_result.exit_code != 0 {
          fail("Subprocess build % failed with exit code %.", it_index, process_result.exit_code);
        }
      }
    }
    if !made_progress {
      sleep_milliseconds(1);
    }
  }
  return true;
}

#scope_file
#import "Process";
#import "Basic";
