import bodyClass from "discourse/helpers/body-class";
import hideApplicationFooter from "discourse/helpers/hide-application-footer";
import hideApplicationHeaderButtons from "discourse/helpers/hide-application-header-buttons";
import hideApplicationSidebar from "discourse/helpers/hide-application-sidebar";
import SingiSmsLoginForm from "../components/singi-sms-login-form.gjs";

export default <template>
  {{bodyClass "login-page"}}
  {{bodyClass "singi-sms-login-page"}}
  {{hideApplicationHeaderButtons "search" "login" "signup" "menu"}}
  {{hideApplicationSidebar}}
  {{hideApplicationFooter}}

  <div class="login-fullpage">
    <div class="login-body">
      <div class="login-left-side">
        <SingiSmsLoginForm />
      </div>
    </div>
  </div>
</template>
