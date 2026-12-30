"""Run Homebrew as the workstation user, reusing Ansible's sudo prompt."""

from ansible.plugins.action import ActionBase


class ActionModule(ActionBase):
    _supports_check_mode = True

    def run(self, tmp=None, task_vars=None):
        result = super().run(tmp, task_vars)
        args = self._task.args.copy()
        # -K lives in the play context, not in a templatable host variable.
        # Keep the password out of facts, task arguments and check-mode runs.
        if not self._task.check_mode and self._play_context.become_pass:
            args["sudo_password"] = self._play_context.become_pass
        result.update(self._execute_module(
            module_name="community.general.homebrew_cask",
            module_args=args,
            task_vars=task_vars,
        ))
        return result
