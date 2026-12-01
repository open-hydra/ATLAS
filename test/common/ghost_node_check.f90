!> Checks of the ghost nodes of grid_mod's extrapolate_nodes: on a block whose nodes are a sum of one function of
!> each index per coordinate (x = a1(i) + b1(j) + c1(k), and so on), the face extrapolation is linear in each index
!> and the edge and corner rules average two such extrapolations, so every ghost node has the closed form
!> A1(i) + B1(j) + C1(k), with A1 the linear continuation of a1 beyond the block. A uniform block and a stretched,
!> sheared one; every node of both ghost layers on every face, edge and corner is compared.
program ghost_node_check
  use grid_mod, only: block_type, mesh_cfg
  implicit none

  integer :: nfail = 0

  mesh_cfg%meshType = 3
  mesh_cfg%gc = [2, 2, 2]
  mesh_cfg%delthe = 0.d0
  ! tolerances, as fractions of the block's extent: exact on the uniform block (its spacings are powers of 2), the
  ! largest round-off measured x 100 on the stretched one (6.2e-16 with ifx and gfortran)
  call check_block('uniform', [4, 5, 6], .false., 0.d0)
  call check_block('stretched and sheared', [5, 4, 7], .true., 6.3d-14)

  if (nfail > 0) then
    write(*,'(A,I0,A)') 'ghost-nodes: ', nfail, ' check(s) FAILED'
    stop 1
  endif
  write(*,'(A)') 'ghost-nodes: all checks passed'

contains

  ! one coordinate's term along one index: uniform (h n) or stretched (h (n + s n^2))
  pure real(8) function term(n, h, s)
    integer, intent(in) :: n
    real(8), intent(in) :: h, s
    term = h*(dble(n) + s*dble(n)**2)
  end function term

  ! the term continued linearly beyond 0..m from its two end values
  pure real(8) function cont(n, m, h, s)
    integer, intent(in) :: n, m
    real(8), intent(in) :: h, s
    if (n < 0) then
      cont = term(0, h, s) + dble(n)*(term(1, h, s) - term(0, h, s))
    elseif (n > m) then
      cont = term(m, h, s) + dble(n - m)*(term(m, h, s) - term(m - 1, h, s))
    else
      cont = term(n, h, s)
    endif
  end function cont

  ! coordinate d of node (i, j, k): sum over the three indices of h(d, e) (n_e + s(e) n_e^2)
  function node_of(ijk, n, h, s, ghost) result(x)
    integer, intent(in) :: ijk(3), n(3)
    real(8), intent(in) :: h(3,3), s(3)
    logical, intent(in) :: ghost
    real(8) :: x(3)
    integer :: d, e
    do d = 1, 3
      x(d) = 0.d0
      do e = 1, 3
        if (ghost) then
          x(d) = x(d) + cont(ijk(e), n(e), h(d,e), s(e))
        else
          x(d) = x(d) + term(ijk(e), h(d,e), s(e))
        endif
      enddo
    enddo
  end function node_of

  subroutine check_block(name, n, stretched, tol)
    character(len=*), intent(in) :: name
    integer, intent(in) :: n(3)
    logical, intent(in) :: stretched
    real(8), intent(in) :: tol
    type(block_type) :: b
    real(8) :: h(3,3), s(3), x(3), err, ext
    integer :: i, j, k, g(3), nbad, worst(3)
    g = mesh_cfg%gc
    h = 0.d0
    h(1,1) = 0.25d0; h(2,2) = 0.5d0; h(3,3) = 0.125d0
    s = 0.d0
    if (stretched) then
      h(1,2) = 0.03d0; h(2,3) = -0.02d0; h(3,1) = 0.05d0
      s = [0.07d0, -0.04d0, 0.03d0]
    endif
    b%dim = n
    allocate(b%node(-g(1):n(1)+g(1), -g(2):n(2)+g(2), -g(3):n(3)+g(3)))
    do k = -g(3), n(3) + g(3); do j = -g(2), n(2) + g(2); do i = -g(1), n(1) + g(1)
      b%node(i,j,k)%c = 0.d0
    enddo; enddo; enddo
    do k = 0, n(3); do j = 0, n(2); do i = 0, n(1)
      b%node(i,j,k)%c(1:3) = node_of([i, j, k], n, h, s, .false.)
    enddo; enddo; enddo
    call b%extrapolate_nodes(g)
    ext = maxval(abs(node_of(n + g, n, h, s, .true.))) + maxval(abs(node_of(-g, n, h, s, .true.)))
    err = 0.d0
    nbad = 0
    worst = 0
    do k = -g(3), n(3) + g(3); do j = -g(2), n(2) + g(2); do i = -g(1), n(1) + g(1)
      x = node_of([i, j, k], n, h, s, .true.)
      if (maxval(abs(b%node(i,j,k)%c(1:3) - x)) > tol*ext) nbad = nbad + 1
      if (maxval(abs(b%node(i,j,k)%c(1:3) - x)) > err) then
        err = maxval(abs(b%node(i,j,k)%c(1:3) - x))
        worst = [i, j, k]
      endif
    enddo; enddo; enddo
    write(*,'(2A,I0,A,ES9.2,A,3I3,A)') name, ': nodes off their closed form ', nbad, ', largest difference ', &
      err/ext, ' of the extent, at (', worst, ')'
    if (nbad > 0) then
      nfail = nfail + 1
      write(*,'(A)') '  FAIL: '//name//': ghost nodes off their closed form'
    endif
  end subroutine check_block

end program ghost_node_check
