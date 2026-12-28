submodule (bc_mod) bc_wall_mod
  use bcb_config_mod, only: bcb_wall_fluid_config_t, bcb_wall_solid_config_t, bcb_ablating_config_t, &
                            load_bcb_wall_fluid_config, load_bcb_wall_solid_config, load_bcb_ablating_config
  use input_keys_mod, only: input_keys_refuse_or_warn

  implicit none

contains

  module procedure build_wall_fluid
    implicit none
    type(bcb_wall_fluid_config_t) :: cfg
    character(len=:), allocatable :: option_pairs(:), key
    integer :: nsel

    self % ig_species % n = 0

    call load_bcb_wall_fluid_config(sourceini, section, cfg)

    ! WARNING only: a wall given more than one of q, T, qrad falls to the Eulerian-symmetry
    ! record below (the thermal condition is lost); a key of another family on a wall section (p0,
    ! T0, g, mach, ...) has no field in a 3xx record and is ignored.
    nsel = count([cfg%has_q, cfg%has_T, cfg%has_qrad])
    if (nsel > 1) then
      write(*,'(A)') '[WARNING] section ['//trim(self%name)//'] (wall): more than one of q, T, qrad is given, the wall is'// &
                     ' written as BC 300 (Eulerian symmetry, no thermal condition): keep one of them'
    endif
    do while (sourceini%loop(section_name=section, option_pairs=option_pairs))
      key = trim(option_pairs(1))
      if (.not. inlet_family_key(key)) cycle
      write(*,'(A)') '[WARNING] key '//key//' of section ['//trim(self%name)//']: not honoured by a wall (BC 300-302),'// &
                     ' the record carries q or T, ks, eps only: the key is ignored'
    enddo

    ! Heat flux, roughness (if 0, smooth wall), and emissivity
    if (cfg%has_q .and. .not. cfg%has_T .and. .not. cfg%has_qrad) then
      self % ig_id = 301
      self % ig_n = 3
      allocate(self % ig_properties(1:self % ig_n))
      self % ig_properties(1:3) = [cfg%q, cfg%ks, cfg%eps]
    
    ! Temperature, roughness (if 0, smooth wall), and emissivity
    elseif (cfg%has_T .and. .not. cfg%has_q .and. .not. cfg%has_qrad) then
      self % ig_id = 302
      self % ig_n = 3
      allocate(self % ig_properties(1:self % ig_n))
      self % ig_properties(1:3) = [cfg%T, cfg%ks, cfg%eps]

    ! Eulerian symmetry
    else
      self % ig_n = 0
      self % ig_id = 300

    endif

  contains
    !> A key of the inlet/outlet family (the 4xx records): state, direction, composition, turbulence
    !> and the time series; the per-face ini also carries internal keys, which are not reported.
    logical function inlet_family_key(key)
      implicit none
      character(len=*), intent(in) :: key
      inlet_family_key = any(key == [character(len=14) :: 'p0', 'T0', 'h0', 'g', 'mach', 'p', 'un', 'alpha', 'beta', 'rf', &
                             'time-file', 'line-file', 'p0-time-file', 'p-time-file', 'periodic', 'Ae_At', 'psub', 'psup', &
                             'a1-a3', 'nuTilde', 'k', 'omega', 'Rij', 'nrans', 'eq-OG', 'eq-CEA-file', 'eq-CEA-section', &
                             'u', 'v', 'w'])
      if (.not. inlet_family_key .and. len(key) > 1) inlet_family_key = key(1:1) == 'y'
    end function inlet_family_key
  end procedure build_wall_fluid


  module procedure build_wall_solid
    implicit none
    type(bcb_wall_solid_config_t) :: cfg
    type(bcb_ablating_config_t)   :: abl
    character(len=:), allocatable :: given

    call load_bcb_wall_solid_config(sourceini, section, cfg)
    call load_bcb_ablating_config(sourceini, section, abl)

    ! Ablating wall (FUSS BC 306): lambda, Tinf, bprime-file, env-file. Selected by ablating = T before
    ! the records below, whose keys it does not carry
    if (abl%ablating) then
      given = ''
      if (.not. abl%has_lambda)      given = given//', lambda'
      if (.not. abl%has_Tinf)        given = given//', Tinf'
      if (.not. abl%has_bprime_file) given = given//', bprime-file'
      if (.not. abl%has_env_file)    given = given//', env-file'
      if (len(given) > 0) then
        write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (ablating wall, BC 306): missing key(s) '//given(3:)// &
                       ': the record is lambda, Tinf, bprime-file, env-file'
        stop 1
      endif
      if (trim(abl%env_file) == 'none') then
        write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (ablating wall, BC 306): env-file = none, the wall'// &
                       ' needs its environment time table (only bprime-file may be none)'
        stop 1
      endif
      call check_bare_name(self, 'bprime-file', abl%bprime_file)
      call check_bare_name(self, 'env-file', abl%env_file)
      given = ''
      if (cfg%has_q)          given = given//', q'
      if (cfg%has_q_timefile) given = given//', q-time-file'
      if (cfg%has_T)          given = given//', T'
      if (cfg%has_T_timefile) given = given//', T-time-file'
      if (cfg%has_qrad)       given = given//', qrad'
      if (cfg%has_hconv)      given = given//', hconv'
      if (cfg%has_eps)        given = given//', eps'
      if (cfg%has_Tref)       given = given//', Tref'
      if (len(given) > 0) call input_keys_refuse_or_warn('section ['//trim(self%name)//'] (ablating wall, BC 306):'// &
                                                         ' key(s) '//given(3:)//' not honoured, the 306 record carries'// &
                                                         ' lambda, Tinf, bprime-file, env-file only')
      self % sp_id = 306
      self % sp_n = 4
      ! sp_time marks the values written as bare file names (write_sp_bc)
      self % sp_properties = [abl%lambda, abl%Tinf, 0.0_R8, 0.0_R8]
      self % sp_time = [.false., .false., .true., .true.]
      self % sp_time_file = [character(len=32) :: '', '', abl%bprime_file, abl%env_file]
      return
    endif

    ! Heat flux
    if (cfg%has_q .and. .not. cfg%has_T .and. .not. cfg%has_qrad) then
      self % sp_n = 1
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))

      self % sp_id = 301
      self % sp_properties(1) = cfg%q
    
    elseif (cfg%has_q_timefile .and. .not. cfg%has_T .and. .not. cfg%has_qrad) then
      self % sp_n = 1
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))
      self % sp_id = 301
      allocate(self % sp_time(1:self % sp_n))
      allocate(self % sp_time_file(1:self % sp_n))
      self % sp_properties(1) = 0.0_R8
      self % sp_time(1) = .true.
      self % sp_time_file(1) = cfg%q_timefile

    ! Temperature
    elseif (cfg%has_T .and. .not. cfg%has_q .and. .not. cfg%has_qrad) then
      self % sp_n = 1
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))

      self % sp_id = 302
      self % sp_properties(1) = cfg%T

    elseif (cfg%has_T_timefile .and. .not. cfg%has_q .and. .not. cfg%has_qrad) then
      self % sp_n = 1
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))
      self % sp_id = 302
      allocate(self % sp_time(1:self % sp_n))
      allocate(self % sp_time_file(1:self % sp_n))
      self % sp_properties(1) = 0.0_R8
      self % sp_time(1) = .true.
      self % sp_time_file(1) = cfg%T_timefile

    ! Convection coefficient, reference temperature, and radiative heat flux
    elseif (cfg%has_hconv .and. cfg%has_qrad .and. cfg%has_Tref) then
      self % sp_n = 3
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))

      self % sp_id = 303
      self % sp_properties(1:3) = [cfg%hconv, cfg%qrad, cfg%Tref]

    ! Radiative heat flux
    elseif (cfg%has_eps .and. cfg%has_Tref .and. .not. cfg%has_hconv) then
      self % sp_n = 2
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))

      self % sp_id = 304
      self % sp_properties(1:2) = [cfg%eps, cfg%Tref]

    ! Convective and radiative heat flux
    elseif (cfg%has_hconv .and. cfg%has_eps .and. cfg%has_Tref .and. .not. cfg%has_qrad) then
      self % sp_n = 3
      if (.not.allocated(self % sp_properties)) allocate(self % sp_properties(1:self % sp_n))

      self % sp_id = 305
      self % sp_properties(1:3) = [cfg%hconv, cfg%eps, cfg%Tref]

    ! No record matches the keys (q and T together, a key without its partners, none of them): the faces
    ! keep BC id 0, as upstream writes them; WARNING only, like the fluid wall with more than one of q, T, qrad
    else
      given = ''
      if (cfg%has_q)          given = given//', q'
      if (cfg%has_q_timefile) given = given//', q-time-file'
      if (cfg%has_T)          given = given//', T'
      if (cfg%has_T_timefile) given = given//', T-time-file'
      if (cfg%has_qrad)       given = given//', qrad'
      if (cfg%has_hconv)      given = given//', hconv'
      if (cfg%has_eps)        given = given//', eps'
      if (cfg%has_Tref)       given = given//', Tref'
      if (len(given) == 0) given = ', none of them'
      write(*,'(A)') '[WARNING] section ['//trim(self%name)//'] (solid wall): the keys given ('//given(3:)//') select none of'// &
                     ' the records 301 (q), 302 (T), 303 (hconv, qrad, Tref), 304 (eps, Tref), 305 (hconv, eps, Tref):'// &
                     ' its faces are written with BC id 0 (no wall condition)'
    endif

  end procedure build_wall_solid


  module procedure build_connection_solid
    implicit none
    type(bcb_ablating_config_t)   :: abl
    character(len=:), allocatable :: given

    call load_bcb_ablating_config(sourceini, section, abl)
    if (.not. abl%ablating) return

    given = ''
    if (.not. abl%has_Tinf)        given = given//', Tinf'
    if (.not. abl%has_bprime_file) given = given//', bprime-file'
    if (len(given) > 0) then
      write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (coupled ablating wall, BC 307): missing key(s) '//given(3:)// &
                     ': the record is the 103 connection integers, then Tinf, bprime-file'
      stop 1
    endif
    if (trim(abl%bprime_file) == 'none') then
      write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (coupled ablating wall, BC 307): bprime-file = none, but a'// &
                     ' coupled face always runs the B'' balance (chem = 1): give its B'' table'
      stop 1
    endif
    call check_bare_name(self, 'bprime-file', abl%bprime_file)
    given = ''
    if (abl%has_lambda)   given = given//', lambda'
    if (abl%has_env_file) given = given//', env-file'
    if (len(given) > 0) call input_keys_refuse_or_warn('section ['//trim(self%name)//'] (coupled ablating wall, BC 307):'// &
                                                       ' key(s) '//given(3:)//' not honoured, a coupled face runs at'// &
                                                       ' lambda = 0 with p_w, rhoeUeCH, h_r, q_rad from the exchange')
    ! A request: written as 307 where the connection pass makes the cell a 103 with a gas block
    ! (check_coupled_ablating refuses any other outcome); Tinf as a number, the B' table bare
    self % sp_id = 307
    self % sp_n = 2
    self % sp_properties = [abl%Tinf, 0.0_R8]
    self % sp_time = [.false., .true.]
    self % sp_time_file = [character(len=32) :: '', abl%bprime_file]
  end procedure build_connection_solid


  module procedure check_ablating_keys
    implicit none
    type(bcb_ablating_config_t)   :: abl
    character(len=:), allocatable :: given, phase_label

    call load_bcb_ablating_config(sourceini, section, abl)
    if (.not. abl%ablating) then
      given = ''
      if (abl%has_lambda)      given = given//', lambda'
      if (abl%has_Tinf)        given = given//', Tinf'
      if (abl%has_bprime_file) given = given//', bprime-file'
      if (abl%has_env_file)    given = given//', env-file'
      if (len(given) > 0) call input_keys_refuse_or_warn('section ['//trim(self%name)//']: key(s) '//given(3:)// &
                                                         ' not honoured without ablating = T (the ablating wall of a'// &
                                                         ' solid phase: BC 306 on a wall, 307 on a connection)')
      return
    endif
    if (phase%type == 'SP' .and. (trim(self%definition) == trim(MARKER_WALL) .or. &
                                  trim(self%definition) == trim(MARKER_CONN))) return

    if (phase%type /= 'SP') then
      phase_label = 'phase '//trim(phase%name)
      if (len_trim(phase%name) == 0) phase_label = 'the unnamed phase'
      write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (type = '//trim(self%definition)//'): ablating = T on a'// &
                     ' face of '//phase_label//' ('//phase%type//'), which is not a solid phase: the ablating wall is'// &
                     ' the FUSS side (BC 306 on a wall, 307 on a connection), the gas side of a coupled ablating wall'// &
                     ' stays 103 (a connection without ablating)'
    elseif (trim(self%definition) == trim(MARKER_CHIM)) then
      write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (type = chimera): ablating = T, but the coupled ablating'// &
                     ' wall 307 needs a conforming interface, matched face centre to face centre: declare the face'// &
                     ' connection'
    else
      write(*,'(A)') '[ERROR] section ['//trim(self%name)//'] (type = '//trim(self%definition)//'): ablating = T is'// &
                     ' read on a wall (BC 306) or a connection (BC 307) of a solid phase only'
    endif
    stop 1
  end procedure check_ablating_keys


  !> A file name of a 306/307 record is written bare and read list-directed by FUSS: a blank, comma, slash,
  !> semicolon, quote or asterisk would end or split the value, and the solver would open another file
  subroutine check_bare_name(self, key, name)
    implicit none
    class(bc_t),      intent(in) :: self
    character(len=*), intent(in) :: key, name
    character(len=*), parameter  :: separators = ' ,/;*''"'//achar(9)

    if (len_trim(name) > 0) then
      if (scan(trim(adjustl(name)), separators) == 0) return
    endif
    write(*,'(A)') '[ERROR] key '//key//' of section ['//trim(self%name)//']: "'//trim(name)//'" is not a bare'// &
                   ' file name (no blank, comma, slash, semicolon, quote or asterisk: the solver reads the record'// &
                   ' list-directed and opens INPUT/<name>)'
    stop 1
  end subroutine check_bare_name

end submodule bc_wall_mod
